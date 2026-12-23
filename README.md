# Análisis de rentabilidad de un ecommerce ModaYa

Proyecto de práctica con **datos ficticios generados con IA**.

## Problema
Las ventas de ModaYa crecieron, pero la utilidad cayó. ¿Por qué y qué hacer?

## Hallazgos (junio-noviembre, 2025 vs. 2026)
- Ventas +47,5 % y utilidad -41,9 %. Margen de 21,0 % a 8,3 %.
- Descuento en Marketplace: de 7,4 % a 20,7 %.
- Devoluciones de Calzado: de 5,4 % a 29,5 %, sobre todo por talla.
- Costo de envío: cerca de +45 %.
- Redes sociales: resultado de +962 a -8.306 USD.

![Margen](images/margen_mensual.png)
![Descuento](images/descuento_canal.png)
![Devoluciones](images/devoluciones.png)

## Recomendaciones
Ajustar la inversión en redes sociales, limitar descuentos en Marketplace,
publicar una guía de tallas y renegociar el envío.

## Cómo ejecutarlo
    python -m pip install -r requirements.txt
    python src/cargar_bd.py
    python src/analisis.py

## Supuestos
Un pedido devuelto no genera venta ni costo de producto, pero sí envío.
Se excluyen 8 líneas con cantidad 100 por considerarse atípicas.
La rentabilidad por canal de marketing atribuye las compras al canal de adquisición.
