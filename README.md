# Paladin Buffs Forever

Addon para **WoW Forever** (`Interface: 16001`) con una interfaz moderna inspirada en Decursive para gestionar y lanzar bendiciones y auras de Paladín en solitario, grupo y banda.

## Características

- **Interfaz moderna estilo Decursive**: cuadrícula compacta de casillas clicables con código de colores por estado:
  - **Rojo**: el jugador necesita el bufo correspondiente según la prioridad de su clase.
  - **Ámbar**: tu bendición está próxima a expirar (umbral configurable).
  - **Verde**: ya tiene puesta tu bendición (clic normal protegido para no sobrescribir; `Shift + Clic izquierdo` fuerza el relanzado) o ya tiene todos los bufos configurados activos.
  - **Gris**: jugador muerto, desconectado o fuera de rango.
- **Rotación automática de prioridades**: si otro paladín ya aplicó la prioridad 1 de la clase, rota automáticamente a la siguiente prioridad libre (y así sucesivamente). Si ya tiene todas las prioridades activas, siempre se muestra en verde.
- **Prioridades por defecto configurables y guardadas (`PaladinBuffsForeverDB`)**:
  - **Warlock**: Kings → Wisdom → Might
  - **Mage**: Wisdom → Kings → Might
  - **Priest**: Wisdom → Kings → Might
  - **Warrior**: Kings → Might → Wisdom
  - **Paladin**: Kings → Might → Wisdom
  - **Rogue**: Kings → Might → Wisdom
  - **Druid**: Kings → Might → Wisdom
  - **Shaman**: Kings → Wisdom → Might
  - **Hunter**: Kings → Might → Wisdom
- **Alerta de Aura en rojo**: botón dedicado en la cabecera que se ilumina en rojo pulsante cuando no tienes aura activa (o es de otro paladín si está activada la opción). Clic izquierdo activa tu aura; clic derecho o rueda del ratón cambia el aura preferida.
- **Compatible con WoW Forever**: protección contra valores secretos (`issecretvalue`) en combate e instancias y memoria de lanzamientos propios.

## Comandos

- `/pbf` — Mostrar u ocultar el panel.
- `/pbf config` — Abrir la ventana de configuración.
- `/pbf test` — Activar/desactivar el modo de prueba de banda.
- `/pbf lock` — Bloquear o desbloquear la posición del panel.
- `/pbf reset` — Centrar la posición del panel.
- `/pbf lang es` / `/pbf lang en` — Cambiar idioma entre Español e Inglés.
