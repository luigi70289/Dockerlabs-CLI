# Política de seguridad

## Versiones con soporte

Solo se corrige la última versión de la rama `main`. Si usas una copia antigua del script,
actualízala antes de avisar de un fallo.

## Cómo avisar de un fallo de seguridad

Por favor, **no abras un issue público** si el fallo puede poner en peligro a otras personas.

Usa el aviso privado de GitHub:

1. Entra en la pestaña **Security** de este repositorio.
2. Pulsa **Report a vulnerability**.
3. Cuenta qué has encontrado, cómo reproducirlo y qué crees que podría pasar.

Si no ves esa opción, abre un issue normal **sin detalles técnicos** y pide un contacto privado.

## Qué nos interesa

Por ejemplo, fallos en el script que permitan:

- Ejecutar comandos no previstos a partir de un nombre de máquina o de una URL.
- Que se filtren el usuario o la contraseña de DockerLabs al usar la opción `-s`.
- Escribir o borrar archivos fuera de la carpeta de trabajo.

## Qué pasa después

Es un proyecto personal y lo lleva una sola persona, así que no puedo prometer plazos. Intentaré
contestar y arreglarlo lo antes posible, y te avisaré cuando esté corregido.

## Fuera de este proyecto

Los fallos de la web de DockerLabs, de sus máquinas o de sus servidores no son de este repositorio.
Avisa al equipo de [DockerLabs](https://dockerlabs.es) siguiendo su propia política.
