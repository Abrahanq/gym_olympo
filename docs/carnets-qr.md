# Carnets QR de los socios — plan

Cómo generar, imprimir y entregar el carnet con QR a cada cliente. Es la parte
que falta para que el control de acceso por QR sirva de algo: hoy la base ya le
asigna un `qr_token` a cada socio, pero nadie tiene forma de verlo ni de
imprimirlo.

El kiosco que lee esos QR vive en el repositorio **`olympo_puerta`**. Este
documento cubre solo lo que pasa de este lado: la pantalla de la app.

## Lo que ya existe y no hay que inventar

`clientes.qr_token` es un `uuid` con `default gen_random_uuid()` y un índice
único. Ya está poblado: al aplicar el `alter table`, Postgres le dio un valor
distinto a cada fila.

Y ya está probado de punta a punta que un token de esa columna abre la puerta.
Lo único que falta es que el socio pueda llevárselo en el bolsillo.

## Las tres reglas del contenido

**1. El QR contiene SOLO el uuid.** Nunca el `id`, nunca el
`numero_membresia`, nunca la cédula.

El motivo es concreto: `numero_membresia` viene de una secuencia y va 10, 11,
12… Si el QR llevara ese número, cualquier socio imprimiría el del vecino en
treinta segundos. Un uuid v4 aleatorio no se adivina.

**2. Se codifica en mayúsculas y sin guiones.** Los 32 hexadecimales entran así
en el modo alfanumérico del estándar QR, y el código baja de 29×29 a 25×25
módulos. Son unos 15 cm más de distancia de lectura con la misma cámara,
gratis. Con guiones el texto pasa a modo byte y sube a 29×29.

```dart
final contenido = cliente.qrToken.replaceAll('-', '').toUpperCase();
```

El kiosco acepta las dos formas —`normalizar_token()` hace de puente— así que
un carnet viejo con guiones sigue funcionando. Pero los nuevos van compactos.

**3. Se genera en el dispositivo, con `qr_flutter`.** Nada de servicios web que
generen la imagen: no hay internet en el local, y además mandarles el token
sería regalarlo.

## La pantalla

En la ficha del cliente (`lib/features/clientes/cliente_detalle_screen.dart`),
un botón que abre el carnet.

### Qué lleva el carnet

- El QR, grande y con **margen blanco generoso** alrededor. Un QR sin zona
  tranquila es mucho más difícil de leer, y eso arruina el alcance.
- Nombre y apellido.
- Número de membresía.
- El logo del gimnasio.
- **Nada más.** Ni la cédula, ni el teléfono, ni la fecha de vencimiento: un
  carnet se pierde, y cuanto menos diga, mejor. La fecha además quedaría
  desactualizada en la siguiente renovación y confundiría a todo el mundo.

### Tamaño de impresión

**Hay que medirlo, no elegirlo a ojo.** El alcance de lectura escala con el
lado del QR, y el número que lo predice es **píxeles por módulo** en la imagen
que capta la cámara: por debajo de unos 3 px/módulo el decodificador empieza a
fallar aunque siga detectando el cuadrado.

En `olympo_puerta` hay un banco de medición para esto:

```bash
make medir
```

Desactiva el antirrebote, y sobre una ventana móvil reporta qué porcentaje de
intentos detecta y cuántos decodifica, con el tamaño en px/módulo. Se imprime
un QR, se aleja despacio y se anota dónde `decodifica` cae a cero.

**Anotar siempre el tamaño de impresión junto a la distancia.** Una distancia
sin el tamaño del carnet al lado no significa nada.

## Regenerar un carnet perdido

```sql
update clientes set qr_token = gen_random_uuid() where id = $1;
```

Invalida el carnet anterior **al instante**, sin tocar nada más. Es la respuesta
correcta a «se me perdió el carnet» y también a «creo que alguien lo fotografió».

En la interfaz tiene que **pedir confirmación**: es una acción destructiva
—quien tenga el carnet viejo se queda afuera— y conviene que sea difícil de
tocar por error.

## Imprimir en tanda

Cuando se emiten carnets para todos los socios de una vez, una hoja con varios
por página ahorra bastante papel. Conviene:

- Un formato de tarjeta estándar (85,6 × 54 mm, como una tarjeta bancaria) para
  que entren en la billetera. Con ese tamaño el QR puede ocupar unos 35 mm de
  lado, que es holgado.
- Marcas de corte.
- Poder filtrar a quiénes se les imprime: solo los activos, solo los de un
  plan, solo los que todavía no tienen carnet.

## Lo que hay que decidir antes de imprimir

**1. ¿Carnet impreso o QR en el teléfono?** Cambia bastante:

- *Impreso*: hay que imprimirlos y entregarlos, pero se lee de forma
  consistente y no depende de que el socio tenga batería.
- *En el teléfono*: cero logística, pero el brillo y los reflejos de las
  pantallas son el caso difícil para una cámara, y a veces hay que pedirle a la
  persona que baje el brillo o use modo oscuro.

Está sin resolver y conviene probarlo con la cámara real antes de decidir. Nada
impide soportar los dos.

**2. ¿Se plastifican?** Un carnet de papel en un bolso de gimnasio dura poco, y
un QR arrugado o borroso no lee. El plástico brillante, en cambio, puede
reflejar la luz justo encima del código. Si se plastifica, conviene el
laminado mate.

**3. ¿Hay fotos de los socios?** No hacen falta para el QR, pero si existen
—aunque sea en un Excel o en fotos sueltas— cambian el diseño del carnet y
también la pantalla de bienvenida del kiosco, que ya tiene el hueco reservado
con las proporciones finales.

## Cómo encaja con el resto

| Pieza | Dónde vive |
|---|---|
| `clientes.qr_token`, `validar_acceso()` | esquema, aplicado en la base local |
| Esta pantalla | este repositorio |
| El lector, el kiosco, la puerta | `olympo_puerta` |
| Medir el alcance | `olympo_puerta`, `make medir` |

El token que muestre esta pantalla tiene que abrir la puerta en el kiosco. Es
el criterio de aceptación que une los dos repositorios, y se prueba con una
persona a cada lado.
