import Link from 'next/link'
import { redirect } from 'next/navigation'
import { AlertTriangle, ArrowLeft, CheckCircle2, Clock3, ExternalLink, ShieldCheck } from 'lucide-react'
import { createClient } from '@/lib/supabase/server'
import { supabaseAdmin } from '@/lib/supabase/admin'
import IssueActions from './_components/IssueActions'

const categoryLabels: Record<string, string> = {
  incomplete_work: 'Trabajo incompleto',
  issue_persists: 'El problema persiste',
  damage: 'Daños durante el servicio',
  price_disagreement: 'Diferencia de precio o cobro',
  other: 'Otro problema',
}

const issueStatusLabels: Record<string, string> = {
  open: 'Abierto',
  in_review: 'En revisión',
  resolved: 'Resuelto',
  dismissed: 'Descartado',
}

const requestStatusLabels: Record<string, string> = {
  pending: 'Pendiente',
  assigned: 'Asignado',
  in_progress: 'En progreso',
  awaiting_customer_confirmation: 'Esperando confirmación',
  disputed: 'En disputa',
  completed: 'Completado',
  cancelled: 'Cancelado',
}

const issueStatusStyles: Record<string, string> = {
  open: 'bg-amber-500/10 text-amber-700 dark:text-amber-300',
  in_review: 'bg-blue-500/10 text-blue-700 dark:text-blue-300',
  resolved: 'bg-emerald-500/10 text-emerald-700 dark:text-emerald-300',
  dismissed: 'bg-muted text-muted-foreground',
}

export const dynamic = 'force-dynamic'
export const revalidate = 0

export default async function IncidenciasPage() {
  const supabase = await createClient()
  const { data: { user }, error: authError } = await supabase.auth.getUser()

  if (authError || !user) redirect('/login')
  if (user.app_metadata?.role !== 'admin') redirect('/cerrajero')

  const { data: issues, error } = await supabaseAdmin
    .from('service_request_issues')
    .select('id, service_request_id, category, details, status, reported_at, resolved_at, resolution_action, resolution_notes, reviewed_by, review_started_at, resolved_by')
    .order('reported_at', { ascending: false })

  type RequestSummary = { id: string; status: string; service_type: string; service_needed: string }

  const requestIds = (issues ?? []).map((issue) => issue.service_request_id)
  const { data: requests } = requestIds.length
    ? await supabaseAdmin
        .from('service_requests')
        .select('id, status, service_type, service_needed')
        .in('id', requestIds)
    : { data: [] as { id: string; status: string; service_type: string; service_needed: string }[] }
  const requestSummaries = (requests ?? []) as RequestSummary[]
  const requestById = new Map<string, RequestSummary>(requestSummaries.map((request) => [request.id, request]))
  const { data: assignments } = requestIds.length
    ? await supabaseAdmin
        .from('service_assignments')
        .select('service_request_id, status, accepted_at, locksmiths(first_name, last_name, business_name)')
        .in('service_request_id', requestIds)
        .order('accepted_at', { ascending: false })
    : { data: [] as { service_request_id: string; status: string; accepted_at: string; locksmiths: unknown }[] }
  const latestAssignmentByRequest = new Map<string, { status: string; locksmiths: unknown }>()
  for (const assignment of assignments ?? []) {
    if (!latestAssignmentByRequest.has(assignment.service_request_id)) {
      latestAssignmentByRequest.set(assignment.service_request_id, {
        status: assignment.status,
        locksmiths: assignment.locksmiths,
      })
    }
  }

  const allIssues = issues ?? []
  const counts = {
    open: allIssues.filter((issue) => issue.status === 'open').length,
    in_review: allIssues.filter((issue) => issue.status === 'in_review').length,
    resolved: allIssues.filter((issue) => issue.status === 'resolved').length,
    dismissed: allIssues.filter((issue) => issue.status === 'dismissed').length,
  }

  return (
    <main className="min-h-screen bg-background px-4 py-8 text-foreground sm:px-6">
      <div className="mx-auto max-w-5xl">
        <Link href="/dashboard/solicitudes" className="inline-flex items-center gap-2 text-sm text-muted-foreground hover:text-foreground">
          <ArrowLeft className="h-4 w-4" /> Volver a solicitudes
        </Link>

        <header className="mt-5 flex items-start gap-3">
          <div className="flex h-12 w-12 shrink-0 items-center justify-center rounded-2xl bg-amber-500/10 text-amber-600">
            <AlertTriangle className="h-6 w-6" />
          </div>
          <div>
            <h1 className="text-2xl font-bold sm:text-3xl">Reportes de problemas</h1>
            <p className="mt-1 text-sm text-muted-foreground">
              Toma los casos, documenta la revisión y decide qué debe ocurrir con el servicio.
            </p>
          </div>
        </header>

        <section className="mt-6 grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
          {[
            { label: 'Abiertos', value: counts.open, icon: AlertTriangle },
            { label: 'En revisión', value: counts.in_review, icon: Clock3 },
            { label: 'Resueltos', value: counts.resolved, icon: CheckCircle2 },
            { label: 'Descartados', value: counts.dismissed, icon: ShieldCheck },
          ].map((item) => {
            const Icon = item.icon
            return (
              <div key={item.label} className="rounded-2xl border bg-card p-4">
                <div className="flex items-center gap-2 text-sm text-muted-foreground"><Icon className="h-4 w-4" />{item.label}</div>
                <p className="mt-2 text-2xl font-bold tabular-nums">{item.value}</p>
              </div>
            )
          })}
        </section>

        {error ? (
          <section className="mt-8 rounded-2xl border border-red-500/30 bg-red-500/5 p-5 text-sm">
            No se pudieron cargar los reportes. Verifica que la migración 009 esté aplicada.
          </section>
        ) : !allIssues.length ? (
          <section className="mt-8 rounded-2xl border bg-card p-8 text-center">
            <Clock3 className="mx-auto h-8 w-8 text-muted-foreground" />
            <h2 className="mt-3 font-semibold">No hay reportes todavía</h2>
            <p className="mt-1 text-sm text-muted-foreground">Cuando un cliente reporte un problema, aparecerá aquí.</p>
          </section>
        ) : (
          <section className="mt-8 space-y-4">
            {allIssues.map((issue) => {
              const linkedRequest = requestById.get(issue.service_request_id)
              const latestAssignment = latestAssignmentByRequest.get(issue.service_request_id)
              const rawLocksmith = latestAssignment?.locksmiths
              const locksmith = Array.isArray(rawLocksmith) ? rawLocksmith[0] : rawLocksmith
              const locksmithRecord = locksmith && typeof locksmith === 'object'
                ? locksmith as { first_name?: string; last_name?: string; business_name?: string | null }
                : null
              const locksmithName = locksmithRecord?.business_name || [locksmithRecord?.first_name, locksmithRecord?.last_name].filter(Boolean).join(' ')
              return (
                <article key={issue.id} className="rounded-2xl border bg-card p-5 shadow-sm sm:p-6">
                  <div className="flex flex-col gap-4 sm:flex-row sm:items-start sm:justify-between">
                    <div className="min-w-0 flex-1">
                      <div className="flex flex-wrap items-center gap-2">
                        <h2 className="font-semibold">{categoryLabels[issue.category] ?? issue.category}</h2>
                        <span className={`rounded-full px-2.5 py-1 text-xs font-semibold ${issueStatusStyles[issue.status] ?? 'bg-muted text-muted-foreground'}`}>
                          {issueStatusLabels[issue.status] ?? issue.status}
                        </span>
                      </div>
                      <p className="mt-3 whitespace-pre-wrap break-words text-sm">{issue.details}</p>
                      <p className="mt-3 text-xs text-muted-foreground">
                        Reportado: {new Intl.DateTimeFormat('es-MX', { dateStyle: 'medium', timeStyle: 'short' }).format(new Date(issue.reported_at))}
                      </p>
                      <div className="mt-3 flex flex-wrap gap-2 text-xs">
                        {linkedRequest && <span className="rounded-lg bg-muted px-2.5 py-1.5">Servicio: {requestStatusLabels[linkedRequest.status] ?? linkedRequest.status}</span>}
                        {linkedRequest && <span className="rounded-lg bg-muted px-2.5 py-1.5">{linkedRequest.service_type} · {linkedRequest.service_needed}</span>}
                        {latestAssignment && <span className="rounded-lg bg-muted px-2.5 py-1.5">Asignación: {latestAssignment.status}</span>}
                        {Boolean(locksmithName) && <span className="rounded-lg bg-muted px-2.5 py-1.5">Cerrajero: {locksmithName}</span>}
                      </div>
                      <p className="mt-2 break-all text-xs text-muted-foreground">Solicitud: {issue.service_request_id}</p>
                    </div>
                    <Link
                      href={`/dashboard/solicitudes/${issue.service_request_id}`}
                      className="inline-flex shrink-0 items-center justify-center gap-2 rounded-xl border px-3 py-2 text-sm font-semibold hover:bg-muted"
                    >
                      Abrir solicitud <ExternalLink className="h-4 w-4" />
                    </Link>
                  </div>

                  <IssueActions
                    issueId={issue.id}
                    issueStatus={issue.status}
                    resolutionAction={issue.resolution_action}
                    resolutionNotes={issue.resolution_notes}
                    resolvedAt={issue.resolved_at}
                  />
                </article>
              )
            })}
          </section>
        )}

        <p className="mt-6 text-xs text-muted-foreground">
          Cada resolución requiere una nota. Las decisiones actualizan la incidencia y el estado del servicio de forma transaccional. Las notificaciones al cliente se incorporarán en un bloque posterior.
        </p>
      </div>
    </main>
  )
}
