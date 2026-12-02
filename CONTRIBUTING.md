# Cómo contribuir

Gracias por querer mejorar Dockerlabs-CLI. Cualquier ayuda cuenta, desde corregir una errata
hasta proponer una opción nueva.

## Antes de empezar

- Si encuentras un fallo o tienes una idea, abre un [issue](../../issues). Hay plantillas para
  que sea más fácil.
- Si vas a cambiar algo grande, abre primero un issue para comentarlo. Así evitas trabajar en algo
  que luego no encaje.
- Este proyecto **no es oficial**: no tiene relación con DockerLabs. Mantén ese respeto por su web
  y sus [condiciones de uso](https://dockerlabs.es/condiciones-uso).

## Proponer un cambio

1. Haz un *fork* del repositorio.
2. Crea una rama con un nombre que diga qué cambias (por ejemplo `arregla-opcion-w`).
3. Haz el cambio. Mantén el estilo del script: Bash, textos en español y mensajes con colores como
   los que ya hay.
4. Comprueba que no falla la sintaxis con `bash -n dockerlabs.sh` y prueba la opción que has tocado.
5. Abre un *pull request* y cuenta qué cambia y por qué. Si es un cambio pequeño, con una frase vale.

## Cosas que no vamos a aceptar

- Cambios que hagan muchas peticiones seguidas a DockerLabs o descarguen todas las máquinas de golpe.
- Código que guarde o envíe contraseñas o datos personales.
- Funciones pensadas para atacar sistemas reales.
- Subir máquinas o writeups dentro del repositorio: son de sus autores.

## Licencia de tus contribuciones

Este proyecto usa la [PolyForm Noncommercial 1.0.0](LICENSE). Al abrir un *pull request* aceptas que
tu aportación se publique bajo esa misma licencia.

## Fallos de seguridad

No los publiques en un issue. Mira [SECURITY.md](SECURITY.md).
