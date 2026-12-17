import { NextResponse } from 'next/server'
import { createClient } from '@/lib/supabase/server'
import { supabaseAdmin } from '@/lib/supabase/admin'

export const runtime = 'nodejs'

const privateHeaders = {
  'Cache-Control': 'private, no-store, max-age=0',
  'X-Content-Type-Options': 'nosniff',
}

const resolutionActions = new Set([
  'complete_service',
  'reopen_service',
  'return_to_confirmation',
  'dismiss',
])

type ActionPayload = {
  action?: unknown
  resolutionAction?: unknown
  resolutionNotes?: unknown
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value)
}

function errorResponse(message: string, status: number) {
  return NextResponse.json({ error: message }, { status, headers: privateHeaders })
}

export async function POST(
  request: Request,
  { params }: { params: Promise<{ id: string }> }
) {
  const authClient = await createClient()
  const { data: { user }, error: authError } = await authClient.auth.getUser()

  if (authError || !user) return errorResponse('Debes iniciar sesión.', 401)
  if (user.app_metadata?.role !== 'admin') {
    return errorResponse('No tienes permiso para gestionar incidencias.', 403)
  }

  try {
    const { id } = await params
    if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(id)) {
      return errorResponse('Identificador de incidencia no válido.', 400)
    }

    const body: unknown = await request.json().catch(() => null)
    if (!isRecord(body)) return errorResponse('La petición no tiene un formato válido.', 400)

    const payload = body as ActionPayload
    if (payload.action !== 'take' && payload.action !== 'resolve') {
      return errorResponse('Acción administrativa no válida.', 400)
    }

    let resolutionAction: string | null = null
    let resolutionNotes: string | null = null

    if (payload.action === 'resolve') {
      if (typeof payload.resolutionAction !== 'string' || !resolutionActions.has(payload.resolutionAction)) {
        return errorResponse('Selecciona una resolución válida.', 400)
      }
      if (typeof payload.resolutionNotes !== 'string') {
        return errorResponse('Escribe una nota de resolución.', 400)
      }

      resolutionAction = payload.resolutionAction
      resolutionNotes = payload.resolutionNotes.trim()
      if (resolutionNotes.length < 5 || resolutionNotes.length > 2000) {
        return errorResponse('La nota debe tener entre 5 y 2000 caracteres.', 400)
      }
    }

    const { data, error } = await supabaseAdmin.rpc('admin_manage_service_request_issue', {
      p_issue_id: id,
      p_admin_user_id: user.id,
      p_action: payload.action,
      p_resolution_action: resolutionAction,
      p_resolution_notes: resolutionNotes,
    })

    if (error) {
      const message = error.message ?? ''
      if (message.includes('ADMIN_NOT_AUTHORIZED')) return errorResponse('No tienes permiso para gestionar incidencias.', 403)
      if (message.includes('ISSUE_NOT_FOUND') || message.includes('REQUEST_NOT_FOUND')) return errorResponse('No se encontró la incidencia o su solicitud.', 404)
      if (message.includes('ISSUE_ALREADY_IN_REVIEW')) return errorResponse('Esta incidencia ya está siendo revisada por otro administrador.', 409)
      if (message.includes('ISSUE_NOT_OPEN') || message.includes('ISSUE_NOT_IN_REVIEW') || message.includes('REQUEST_NOT_DISPUTED') || message.includes('REQUEST_HAS_ACTIVE_ASSIGNMENT')) {
        return errorResponse('El estado de la incidencia o del servicio cambió. Actualiza la página y vuelve a revisar el caso.', 409)
      }
      if (message.includes('INVALID_RESOLUTION_ACTION') || message.includes('INVALID_RESOLUTION_NOTES') || message.includes('INVALID_ISSUE_ACTION')) {
        return errorResponse('Revisa la acción y la nota de resolución.', 400)
      }

      console.error('Admin issue management failed:', message)
      return errorResponse('No se pudo actualizar la incidencia. Revisa el registro del servidor.', 500)
    }

    return NextResponse.json({ success: true, result: data }, { status: 200, headers: privateHeaders })
  } catch (error) {
    console.error('Unexpected admin issue action error:', error)
    return errorResponse('Ocurrió un error interno al gestionar la incidencia.', 500)
  }
}
