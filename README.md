# CONTROL BAR — PWA

Aplicación en español para gestión de bar: inventario, movimientos, eventos, tareas, incidencias con fotografía, pedidos y actividad.

## Publicación

Repositorio: https://github.com/juan4angel/gestion-bar

GitHub Pages: Settings → Pages → Deploy from a branch → `main` → `/(root)` → Save. La URL pública será https://juan4angel.github.io/gestion-bar/.

## Sincronización entre móviles (Supabase gratuito)

1. Crear un proyecto en https://supabase.com.
2. En SQL Editor, ejecutar el archivo `supabase.sql` completo.
3. En Project Settings → API, copiar Project URL y la clave pública anon/publishable.
4. En CONTROL BAR → Ajustes, pegar URL y clave y pulsar Guardar y conectar.
5. Crear la cuenta del propietario y el restaurante. Compartir el código de invitación con los trabajadores para que se registren y se unan.

No introducir nunca la clave `service_role` en la aplicación.

## Importante antes de usar con datos reales

Sin configurar Supabase, cada móvil guarda los datos localmente y no sincroniza. Las fotografías del bucket configurado en el SQL tienen acceso público mediante su URL. El esquema inicial permite a los miembros actualizar varias tablas del restaurante; antes de uso comercial, revisar y endurecer permisos de inventario y operaciones sensibles. No usar para datos sensibles hasta revisar esos permisos.

La aplicación cachea la interfaz para apertura básica, pero no dispone de cola de escritura offline: los cambios hechos sin conexión no se sincronizan automáticamente al recuperar Internet. El servicio gratuito de Supabase puede tener límites y pausas por inactividad.
