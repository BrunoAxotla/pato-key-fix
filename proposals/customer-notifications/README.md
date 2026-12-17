# PATO — notificaciones del enlace de seguimiento (propuesta)

> **Estado: borrador para revisión.** Estos archivos no están conectados a la aplicación, no se ejecutan y no modifican Supabase.

## Lo que ya existe

- El formulario crea la solicitud mediante `POST /api/service-requests/tracked`.
- El servidor genera un token aleatorio y guarda únicamente su hash en `customer_tracking_tokens`.
- La pantalla `/seguimiento/[token]` usa ese token para mostrar el seguimiento.
- Al terminar el formulario, el navegador navega directamente a la pantalla de seguimiento. Todavía no se envía el enlace por correo ni por WhatsApp.
- El teléfono es obligatorio y el correo opcional. El formulario no pregunta qué canal desea el cliente ni registra consentimiento específico para mensajes.

La instancia Supabase inspeccionada ya tiene `customer_tracking_tokens` y los campos de auditoría de incidencias que incluye v10. `list_migrations` no devuelve entradas y el archivo SQL v10 no está en `database/`; eso sugiere que parte del esquema se aplicó directamente desde SQL Editor. Antes de numerar o aplicar una nueva migración hay que reconciliar el historial local con la instancia.

## Flujo propuesto

1. En el formulario, pedir cómo quiere recibir el enlace: WhatsApp, correo o ambos. Para correo/ambos, exigir un correo válido. Para WhatsApp, conservar el teléfono requerido y mostrar el número normalizado que se usará.
2. Añadir una casilla de consentimiento específica para enviar **el enlace de seguimiento de esta solicitud** a los canales seleccionados. No reutilizar el consentimiento legal actual como autorización de mensajería.
3. Mantener la creación del token en el servidor y pasar la preferencia elegida al endpoint de creación. El navegador nunca llama directamente a proveedores.
4. Enviar el mismo enlace por cada canal elegido desde código exclusivamente de servidor. No guardar el token ni el URL completo en tablas de auditoría, logs ni errores.
5. Registrar resultado por canal. Un fallo de WhatsApp no debe impedir el envío por correo ni deshacer una solicitud ya creada. La pantalla de seguimiento debe seguir disponible aunque falle la entrega externa y mostrar al cliente una alternativa manual para abrir/compartir su enlace.
6. Definir idempotencia antes de habilitar reintentos; un reenvío de la misma solicitud no debe generar mensajes repetidos accidentalmente.

## Archivos de esta propuesta

- `notification-schema-draft.sql`: esquema **no aplicado** para guardar la preferencia/consentimiento y el resultado de cada intento sin guardar el token, el URL ni el teléfono/correo sin enmascarar.
- `provider-contract.draft.ts`: interfaz independiente de proveedor. No incluye implementaciones ni SDKs.

## Archivos de producción que se tocarían después de aprobar el diseño

1. `app/solicitar/page.tsx` — selector de canal, validación del correo y consentimiento específico.
2. `app/api/service-requests/tracked/route.ts` — validación de preferencia y envío servidor-servidor después de crear el token.
3. `lib/notifications/` — interfaz y adaptadores server-only para el proveedor elegido.
4. `app/seguimiento/[token]/TrackingLive.tsx` o una pantalla de resultado — informar entrega parcial y ofrecer compartir manualmente.
5. Una migración nueva basada en el historial reconciliado de la base real.
6. `.env.example` — nombres de secretos requeridos, nunca sus valores.

Ninguno de esos archivos de producción se modificó como parte de este borrador.

## Decisiones pendientes antes de implementar

- Elegir proveedores para email y WhatsApp, y confirmar que las cuentas/dominios están listos para envío transaccional.
- Definir el texto de consentimiento y si al cliente se le exige elegir al menos un canal o puede continuar solo con la página de seguimiento.
- Determinar el comportamiento si falla un canal: mostrar error y enlace manual, o agregar un botón autenticado con el enlace secreto para reintentar.
- Confirmar retención de los registros de entrega y si se requiere una bandeja administrativa de notificaciones en esta etapa.
- Reconciliar migraciones: en la instancia las tablas/campos existen, pero el historial de migraciones consultado aparece vacío y falta localmente el SQL `009_admin_issue_management.sql`.

## Hallazgo de seguridad del paquete v10

El endpoint administrativo comprueba `user.user_metadata.role`, y la función SQL de v10 confía en `auth.users.raw_user_meta_data ->> 'role'`. Supabase documenta que `user_metadata` es editable por el usuario; no debe ser la fuente de autorización para acciones administrativas. Antes de publicar, ese control debe migrarse a una fuente no editable por el usuario (por ejemplo `app_metadata` con un proceso confiable de asignación de roles, o una tabla de roles protegida). Este borrador no cambia esa autorización.

## Criterios de aceptación

- Solicitud y enlace de seguimiento siguen funcionando si un proveedor está temporalmente fuera de servicio.
- La preferencia y el consentimiento quedan registrados.
- El enlace/token nunca aparece en logs ni en una tabla accesible desde el navegador.
- Cada canal informa éxito/fallo por separado, con protección contra duplicados.
- No hay credenciales de proveedores en código cliente ni variables `NEXT_PUBLIC_`.
- Se valida correo requerido según elección y teléfono normalizado según el contrato del proveedor.
- Las pruebas cubren WhatsApp, email, ambos, fallo parcial, fallo total y repetición de la misma operación.
