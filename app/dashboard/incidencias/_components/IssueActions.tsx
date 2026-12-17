'use client'

import { useState, type FormEvent } from 'react'
import { useRouter } from 'next/navigation'
import { AlertTriangle, CheckCircle2, Loader2, PlayCircle, ShieldCheck } from 'lucide-react'

type ResolutionAction = 'complete_service' | 'reopen_service' | 'return_to_confirmation' | 'dismiss'

type Props = {
  issueId: string
  issueStatus: string
  resolutionAction: string | null
  resolutionNotes: string | null
  resolvedAt: string | null
}

const resolutionLabels: Record<string, string> = {
  complete_service: 'Servicio cerrado por administración',
  reopen_service: 'Solicitud devuelta a pendientes',
  return_to_confirmation: 'Servicio devuelto a confirmación del cliente',
  dismiss: 'Reporte descartado',
}

export default function IssueActions({
  issueId,
  issueStatus,
  resolutionAction,
  resolutionNotes,
  resolvedAt,
}: Props) {
  const router = useRouter()
  const [selectedAction, setSelectedAction] = useState<Exclude<ResolutionAction, 'dismiss'>>('return_to_confirmation')
  const [notes, setNotes] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')

  async function sendAction(payload: {
    action: 'take' | 'resolve'
    resolutionAction?: ResolutionAction
    resolutionNotes?: string
  }) {
    setBusy(true)
    setError('')
    try {
      const response = await fetch(`/api/admin/incidencias/${encodeURIComponent(issueId)}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        cache: 'no-store',
        body: JSON.stringify(payload),
      })
      const result = await response.json().catch(() => null)
      if (!response.ok) {
        setError(result?.error ?? 'No se pudo actualizar la incidencia.')
        return
      }
      router.refresh()
    } catch {
      setError('No se pudo conectar con el servidor.')
    } finally {
      setBusy(false)
    }
  }

  function resolve(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    if (notes.trim().length < 5) {
      setError('Escribe una nota de al menos 5 caracteres para dejar constancia de la decisión.')
      return
    }
    if (!window.confirm('¿Confirmas esta resolución? La solicitud y la incidencia se actualizarán en la base de datos.')) return
    void sendAction({ action: 'resolve', resolutionAction: selectedAction, resolutionNotes: notes.trim() })
  }

  function dismiss() {
    if (notes.trim().length < 5) {
      setError('Escribe el motivo para descartar el reporte (mínimo 5 caracteres).')
      return
    }
    if (!window.confirm('¿Descartar este reporte y devolver el servicio a espera de confirmación del cliente?')) return
    void sendAction({ action: 'resolve', resolutionAction: 'dismiss', resolutionNotes: notes.trim() })
  }

  return (
    <section className="mt-5 rounded-2xl border bg-background/50 p-4">
      {issueStatus === 'open' && (
        <div>
          <h3 className="font-semibold">Siguiente paso</h3>
          <p className="mt-1 text-sm text-muted-foreground">
            Toma el caso para registrar que administración comenzó a revisarlo.
          </p>
          <button
            type="button"
            disabled={busy}
            onClick={() => void sendAction({ action: 'take' })}
            className="mt-4 inline-flex min-h-10 items-center justify-center gap-2 rounded-xl bg-[#E53E3E] px-4 py-2 text-sm font-bold text-white disabled:cursor-not-allowed disabled:opacity-60"
          >
            {busy ? <Loader2 className="h-4 w-4 animate-spin" /> : <PlayCircle className="h-4 w-4" />}
            Tomar caso
          </button>
        </div>
      )}

      {issueStatus === 'in_review' && (
        <form onSubmit={resolve} className="space-y-4">
          <div>
            <h3 className="font-semibold">Resolver incidencia</h3>
            <p className="mt-1 text-sm text-muted-foreground">
              Elige qué debe ocurrir con el servicio y documenta la decisión. No se notificará al cliente automáticamente en este bloque.
            </p>
          </div>

          <div>
            <label htmlFor={`resolution-${issueId}`} className="mb-1.5 block text-sm font-medium">Acción sobre el servicio</label>
            <select
              id={`resolution-${issueId}`}
              value={selectedAction}
              onChange={(event) => setSelectedAction(event.target.value as Exclude<ResolutionAction, 'dismiss'>)}
              disabled={busy}
              className="w-full rounded-xl border bg-card px-3 py-2.5 text-sm outline-none focus:ring-2 focus:ring-[#E53E3E]/40"
            >
              <option value="return_to_confirmation">Devolver al cliente para confirmar</option>
              <option value="reopen_service">Volver a buscar otro cerrajero</option>
              <option value="complete_service">Cerrar como completado por administración</option>
            </select>
          </div>

          <div>
            <label htmlFor={`notes-${issueId}`} className="mb-1.5 block text-sm font-medium">Nota administrativa obligatoria</label>
            <textarea
              id={`notes-${issueId}`}
              value={notes}
              onChange={(event) => setNotes(event.target.value)}
              minLength={5}
              maxLength={2000}
              rows={3}
              required
              disabled={busy}
              placeholder="Qué se revisó, qué se decidió y por qué..."
              className="w-full resize-y rounded-xl border bg-card px-3 py-2.5 text-sm outline-none focus:ring-2 focus:ring-[#E53E3E]/40"
            />
            <p className="mt-1 text-xs text-muted-foreground">{notes.length}/2000 caracteres</p>
          </div>

          <div className="flex flex-col gap-2 sm:flex-row sm:flex-wrap">
            <button
              type="submit"
              disabled={busy || notes.trim().length < 5}
              className="inline-flex min-h-10 items-center justify-center gap-2 rounded-xl bg-[#E53E3E] px-4 py-2 text-sm font-bold text-white disabled:cursor-not-allowed disabled:opacity-50"
            >
              {busy ? <Loader2 className="h-4 w-4 animate-spin" /> : <CheckCircle2 className="h-4 w-4" />}
              Aplicar resolución
            </button>
            <button
              type="button"
              disabled={busy || notes.trim().length < 5}
              onClick={dismiss}
              className="inline-flex min-h-10 items-center justify-center gap-2 rounded-xl border border-amber-500/40 px-4 py-2 text-sm font-semibold text-amber-700 hover:bg-amber-500/10 disabled:cursor-not-allowed disabled:opacity-50 dark:text-amber-300"
            >
              {busy ? <Loader2 className="h-4 w-4 animate-spin" /> : <AlertTriangle className="h-4 w-4" />}
              Descartar reporte
            </button>
          </div>
        </form>
      )}

      {(issueStatus === 'resolved' || issueStatus === 'dismissed') && (
        <div>
          <div className="flex items-center gap-2 font-semibold">
            <ShieldCheck className="h-5 w-5 text-emerald-600" />
            {resolutionLabels[resolutionAction ?? ''] ?? (issueStatus === 'dismissed' ? 'Reporte descartado' : 'Incidencia resuelta')}
          </div>
          {resolutionNotes && <p className="mt-2 whitespace-pre-wrap break-words text-sm text-muted-foreground">{resolutionNotes}</p>}
          {resolvedAt && <p className="mt-2 text-xs text-muted-foreground">Cerrada: {new Intl.DateTimeFormat('es-MX', { dateStyle: 'medium', timeStyle: 'short' }).format(new Date(resolvedAt))}</p>}
        </div>
      )}

      {error && <p role="alert" className="mt-3 rounded-lg bg-red-500/10 p-3 text-sm text-red-600 dark:text-red-300">{error}</p>}
    </section>
  )
}
