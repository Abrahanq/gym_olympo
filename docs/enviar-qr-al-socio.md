# Enviar el QR al socio por WhatsApp

Complementa [carnets-qr.md](carnets-qr.md), que cubre el carnet impreso. Esto
es la vía rápida: un botón en la ficha del cliente que genera el QR como imagen
y abre el selector de compartir del teléfono, con WhatsApp entre las opciones.

Es la forma más barata de entregar el carnet: sin imprimir, sin plastificar,
sin que el socio tenga que pasar por recepción.

## Por qué el selector del sistema y no la API de WhatsApp

WhatsApp **no permite adjuntar un archivo desde un enlace `wa.me`**. Ese esquema
solo lleva texto. Para mandar una imagen hay dos caminos:

- **El selector de compartir del sistema** (`Intent.ACTION_SEND` en Android).
  Funciona con cualquier app instalada, no solo WhatsApp, y no requiere
  permisos ni cuentas de negocio.
- **La API de WhatsApp Business**, que exige registro, un número dedicado y
  plantillas aprobadas. Es lo correcto para mandar cientos de mensajes
  automáticos; para «mandarle el carnet a este socio» es desproporcionado.

Se va con el selector. El paquete es `share_plus`, que ya expone
`Share.shareXFiles`.

## El flujo

1. En la ficha del cliente, un botón **«Enviar carnet»**.
2. Se genera el QR en memoria a partir de `cliente.qrToken`.
3. Se pinta sobre una tarjeta: el QR, el nombre, el número de membresía y el
   logo — lo mismo que lleva el carnet impreso, y **nada más**.
4. Se exporta a PNG y se guarda en un archivo temporal.
5. Se abre el selector con la imagen y un texto corto.

### Generar la imagen

`qr_flutter` dibuja un widget, no un archivo. Para obtener el PNG hay que
rasterizarlo. Dos formas, y conviene la segunda:

- `RepaintBoundary` + `toImage()`: exige que el widget esté montado en pantalla.
  Sirve si el carnet se muestra antes de compartirlo, que además es deseable —
  quien envía debería ver qué está mandando.
- `QrPainter.toImageData()`: no necesita árbol de widgets, pero pinta solo el
  código, sin la tarjeta alrededor.

**Se usa la primera**, mostrando el carnet en un diálogo con el botón de
compartir debajo. Ver antes de enviar evita mandarle a alguien el carnet
equivocado, que en esto es el error más fácil de cometer y el más incómodo.

```dart
final limite = _claveCarnet.currentContext!.findRenderObject()
    as RepaintBoundary;
// pixelRatio 3: el PNG tiene que aguantar que el socio le haga zoom en el
// teléfono y que la cámara del kiosco lo lea desde la pantalla. A ratio 1 el
// QR queda con muy pocos píxeles por módulo y falla justo en el caso que
// importa.
final imagen = await limite.toImage(pixelRatio: 3);
final bytes = await imagen.toByteData(format: ImageByteFormat.png);

final archivo = File('${(await getTemporaryDirectory()).path}/carnet_${cliente.numeroMembresia}.png');
await archivo.writeAsBytes(bytes!.buffer.asUint8List());

await Share.shareXFiles(
  [XFile(archivo.path)],
  text: 'Tu carnet de GYM OLYMPO. Muéstralo en la entrada.',
);
```

### El texto que acompaña

Corto y sin el token. El mensaje viaja por WhatsApp, que lo guarda en los
servidores de Meta y en la copia de seguridad del teléfono: **el token solo debe
estar dentro de la imagen**, no escrito en el texto donde se puede copiar y
reenviar sin querer.

## Lo que hay que tener presente

**Un QR en el teléfono es más difícil de leer que uno impreso.** El brillo y los
reflejos de la pantalla son el caso complicado para la cámara. Vale la pena
incluir en el mensaje una línea del tipo «si no lee, sube el brillo», y probarlo
con la cámara real antes de mandárselo a todo el mundo.

**Compartir el carnet no lo invalida.** Si el socio reenvía la imagen a otra
persona, esa persona entra. Es exactamente el mismo riesgo que prestarle el
carnet impreso, y la respuesta es la misma: regenerar el token, que invalida el
anterior al instante. El anti-passback de 2 minutos limita el uso compartido
simultáneo, pero no es una defensa contra alguien decidido.

**Conviene registrar cuándo se envió.** Si un socio dice que nunca lo recibió,
saber si se le mandó y cuándo ahorra la discusión. Una columna
`clientes.carnet_enviado_at` alcanza.

## Envío en tanda

Mandarle el carnet a todos los socios de una vez **no se puede automatizar con
el selector de compartir**: abre un diálogo por cada uno.

Si hace falta, las opciones son:

- **Generar todos los PNG a una carpeta** y que alguien los mande a mano. Poco
  elegante pero funciona y no depende de nada.
- **WhatsApp Business API**, con lo que implica: número dedicado, registro y
  plantillas aprobadas.

Para un gimnasio de unos cientos de socios, lo primero alcanza — y solo se hace
una vez, porque después cada alta nueva se envía en el momento.

## Criterios de aceptación

- [ ] El botón genera el carnet y se ve antes de enviarlo.
- [ ] El selector ofrece WhatsApp y la imagen llega completa.
- [ ] **El QR recibido por WhatsApp abre la puerta en el kiosco**, leído desde
      la pantalla del teléfono. Es el único criterio que importa de verdad.
- [ ] El texto del mensaje no contiene el token.
- [ ] Regenerar el token hace que el carnet enviado antes deje de funcionar.
