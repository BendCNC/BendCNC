# Manual mode

## Repeat stroke and held pedal (2026-12-11)

With REPEAT on, a completed stroke is not re-armed while the pedal is still held (`bendJogPedal` or backend `bendPedal`). `manualRepeatAwaitPedalRelease` waits for release, then dispatches the next stroke, which needs a fresh pedal tap. Turning REPEAT off clears the wait.

