# OpoTest - Aplicación de Tests para Oposiciones

Aplicación de escritorio (macOS y Windows) desarrollada en **Flutter (Dart)** con base de datos local **SQLite** (`sqflite_common_ffi`), diseñada para practicar exámenes oficiales de convocatorias anteriores de oposiciones sin conexión a internet y sin necesidad de cuenta de usuario ni servidores.

---

## Características principales

- **100% Offline:** Todo se almacena localmente en SQLite en el equipo del usuario.
- **Banco de exámenes oficiales precargados:**
  - Convocatoria 2022 (109 preguntas)
  - Convocatoria 2023 (110 preguntas)
  - Convocatoria 2024 (109 preguntas)
  - Convocatoria 2025 (110 preguntas)
  - *Total: 438 preguntas oficiales*
- **Importador JSON:** Carga nuevos exámenes oficiales mediante selector de archivos, con validación de preguntas, detección de duplicados y tolerancia a errores.
- **Configuración personalizada de test:**
  - Elección de examen específico o banco completo.
  - Inclusión o exclusión de preguntas de reserva.
  - Número de preguntas configurable o todas las disponibles.
  - Modo examen (sin feedback inmediato) o modo práctica (feedback al instante).
  - Temporizador con cuenta regresiva configurable.
- **Pantalla de examen interactiva:**
  - Enunciados y 4 opciones (A, B, C, D) con ajuste dinámico de tamaño de tipografía.
  - Guardado instantáneo en base de datos para reanudar el test en cualquier momento en caso de cierre.
  - Mapa de navegación de preguntas numerado por estados (contestada, en blanco, marcada).
  - Marcado de preguntas para revisión posterior.
  - Atajos de teclado rápidos (teclas A-D / 1-4, flechas de navegación, Intro para avanzar, M para marcar).
- **Cálculo de nota oficial:**
  - Fórmula: $\text{puntos} = \text{aciertos} - (\text{errores} \times \text{penalización})$
  - $\text{nota} = \frac{\max(0, \text{puntos})}{\text{total}} \times 10$
- **Revisión detallada e Historial:**
  - Filtros en revisión: Todas, Falladas, En blanco, Marcadas.
  - Comparación visual de la respuesta dada frente a la respuesta oficial correcta.
  - Repaso de falladas: generación de test exclusivo con preguntas erróneas de intentos previos.
- **Copias de seguridad:** Exportación e importación de la base de datos en un único archivo `.db`.

---

## Requisitos y Compilación

### Requisitos
- Flutter SDK (>= 3.10.0)
- Xcode (para compilar en macOS) o Visual Studio con C++ (para Windows)

### Compilación y ejecución

#### Modo desarrollo:
```bash
flutter pub get
flutter run -d macos # o -d windows
```

#### Compilación de lanzamiento (Release):
```bash
# macOS
flutter build macos --release

# Windows
flutter build windows --release
```
El ejecutable resultante en macOS se genera en `build/macos/Build/Products/Release/app_oposiciones.app` y puede instalarse directamente en `/Applications/OpoTest.app`.
