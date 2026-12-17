/**
 * Proposal only. Not imported by the application and has no provider implementation.
 * Keep all implementations in server-only modules; never expose provider secrets to clients.
 */

export type TrackingNotificationChannel = 'whatsapp' | 'email'

export type TrackingNotificationInput = {
  channel: TrackingNotificationChannel
  destination: string
  trackingUrl: string
  requestId: string
  idempotencyKey: string
}

export type TrackingNotificationResult =
  | { ok: true; providerMessageId: string | null }
  | { ok: false; safeErrorCode: string }

export interface TrackingNotificationProvider {
  readonly channel: TrackingNotificationChannel
  send(input: TrackingNotificationInput): Promise<TrackingNotificationResult>
}
