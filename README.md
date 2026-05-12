# Shawn

Script para Windows hecho con AutoHotkey v2. Su funcion es mantenerse oculto en segundo plano y cerrar rapidamente ventanas privadas/incognito del navegador al presionar una tecla definida.

## Archivos

- `cerrar_incognito.ahk`: script principal.
- `Shawn.ico`: icono valido para compilar el ejecutable.
- `Shawn.exe`: ejecutable final, generado al compilar el script.

## Teclas configuradas

- `CapsLock`: cierra la ventana activa si es un navegador y luego intenta cerrar las ventanas privadas/incognito detectadas.
- `|`: cierra el script oculto.

Puedes cambiar las teclas editando estas lineas en `cerrar_incognito.ahk`:

```ahk
CLOSE_KEYS := ["CapsLock"]
EXIT_KEY := "|"
```

## Como probar el script

1. Instala AutoHotkey v2 desde:
   https://www.autohotkey.com/
2. Haz doble clic en `cerrar_incognito.ahk`.
3. Abre una ventana privada/incognito en tu navegador.
4. Presiona `CapsLock`.
5. Para cerrar el script oculto, presiona `|`.

## Como compilar a Shawn.exe

1. Abre AutoHotkey Dash.
2. Entra a `Compile`.
3. En `Source (script file)`, selecciona:

```text
cerrar_incognito.ahk
```

4. En `Destination (.exe file)`, escribe la ruta donde quieres guardar:

```text
Shawn.exe
```

5. En `Custom Icon (.ico file)`, selecciona:

```text
Shawn.ico
```

6. En `Base File`, usa una base de AutoHotkey v2.
7. Presiona `Convert`.

## Ejecutar al iniciar Windows

Para que `Shawn.exe` se abra automaticamente al prender el PC:

1. Presiona `Win + R`.
2. Escribe:

```text
shell:startup
```

3. Presiona Enter.
4. Copia `Shawn.exe` dentro de esa carpeta.

## Nota importante

Esta version es agresiva para responder mejor cuando una pagina, video o buscador captura teclas. Al presionar `CapsLock`, primero cierra la ventana activa si pertenece a un navegador. Luego busca otras ventanas privadas/incognito usando el titulo visible de la ventana.

Eso significa que si presionas `CapsLock` estando en una ventana normal del navegador, tambien puede cerrarla.
