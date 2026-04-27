# Fardillos (Flutter + Android + iOS)

Aplicacion movil para gestion de fardos con codigos de barras, pensada para trabajo rapido en negocio real.

## Funciones principales

- Escaneo por camara con busqueda instantanea.
- Registro rapido con validaciones y codigo unico.
- Boton **Nuevo similar** para duplicar datos y cambiar solo el codigo.
- Inventario con busqueda y filtros (estado, tipo, marca).
- Control de ventas con precio final y ganancia automatica.
- Compartir backup e importar backup entre dispositivos.
- Boton de camara en registro rapido para escanear codigo y volver al formulario.
- **Eliminacion de fardos**:
  - Desde detalle (boton eliminar).
  - Desde inventario (deslizar a la izquierda).
- Base local SQLite (datos persistentes).

## Tecnologias

- Flutter (Material 3)
- `mobile_scanner`
- `share_plus`
- `file_picker`
- `path_provider`
- `sqflite` + `path`
- `intl`

## Estructura

- `lib/models/bale.dart`: modelo de fardo.
- `lib/data/database_service.dart`: inicializacion de SQLite.
- `lib/data/bale_repository.dart`: consultas y reglas de negocio.
- `lib/data/data_sync_service.dart`: exportacion/importacion de backups.
- `lib/screens/home_screen.dart`: pantalla principal.
- `lib/screens/scanner_screen.dart`: escaner.
- `lib/screens/bale_form_screen.dart`: alta rapida.
- `lib/screens/inventory_screen.dart`: inventario y filtros.
- `lib/screens/bale_detail_screen.dart`: detalle, venta y borrado.

## Ejecutar la app

1. Instala Flutter y Android Studio (con SDK Android).
2. En este proyecto:

```bash
flutter create .
flutter pub get
```

3. Verifica permiso de camara en `android/app/src/main/AndroidManifest.xml`:

```xml
<uses-permission android:name="android.permission.CAMERA" />
```

4. Ejecuta:

```bash
flutter run
```

## Cambiar icono de la app

1. Coloca tu archivo PNG en:
`assets/icons/Fardillos.png`

2. Ejecuta:

```bash
flutter pub get
dart run flutter_launcher_icons
```

3. Compila de nuevo:

```bash
flutter build apk --release
```

## Distribuir APK

```bash
flutter build apk --release
```

Archivo generado:
`build/app/outputs/flutter-apk/app-release.apk`

## Nota iPhone (iOS)

- La app ya queda preparada para iOS (nombre Fardillos, icono iOS y permiso de camara).
- Para compilar iOS necesitas macOS + Xcode.
- Comando de compilacion en Mac:

```bash
flutter build ios --release
```
