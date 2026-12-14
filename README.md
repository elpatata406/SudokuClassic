# Sudoku Classic (SwiftUI · iOS 16+)

App de Sudoku nativa, sin conexión y con tableros infinitos de solución única garantizada.

## Cómo conseguir el .ipa (sin Mac)
1. Cambia `com.tuusuario` en `project.yml` (2 sitios) por tu identificador.
2. Sube esta carpeta a un repositorio de GitHub (rama `main`).
3. Pestaña **Actions → Build IPA** (se lanza sola con cada push; también con *Run workflow*).
4. Al terminar, descarga el artefacto **SudokuClassic-ipa** (un zip con `SudokuClassic.ipa` dentro).
5. Instala el `.ipa` con Sideloadly, AltStore o TrollStore.

Si la compilación falla, el workflow sube un artefacto `build-log` con el log completo.

## Estructura
- `Sources/Engine` – generador, solucionador por backtracking y calificador lógico de dificultad.
- `Sources/Models` – niveles, modos de juego y casilla.
- `Sources/ViewModels` – lógica de partida (selección, notas, deshacer, errores, temporizador).
- `Sources/Views` – interfaz SwiftUI (inicio, tablero, teclado, resultados, estadísticas).
- `Sources/Services` – estadísticas persistentes.

## Ajustes rápidos
Todo lo que define cada nivel está en `Sources/Models/Difficulty.swift`:
pistas (`clueRange`), técnicas exigidas (`minTechnique`/`maxTechnique`) y tiempo del modo
Contrarreloj (`timeLimit`).
