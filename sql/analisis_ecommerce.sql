-- Pedidos  
SELECT *
FROM ventas
LIMIT 20;
-- 1 Diagnosticar calidad de datos 
SELECT
  COUNT(*) AS filas,
  COUNT(*) - COUNT(DISTINCT id_pedido) AS duplicados,
  SUM(fecha LIKE '%/%') AS fechas_otro_formato,
  SUM(costo_envio IS NULL) AS envios_vacios,
  SUM(canal_venta NOT IN ('Web', 'App', 'Marketplace')) AS canales_mal_escritos,
  SUM(cantidad > 10) AS cantidades_atipicas
FROM ventas;
-- 2 Vista ventas_limpia 
DROP VIEW IF EXISTS ventas_limpias;

CREATE VIEW ventas_limpias AS
WITH base AS (
  SELECT DISTINCT
    id_pedido,
    CASE WHEN fecha LIKE '%/%'
         THEN substr(fecha, 7, 4) || '-' || substr(fecha, 4, 2) || '-' || substr(fecha, 1, 2)
         ELSE fecha END AS fecha,
    id_cliente, id_producto, cantidad, precio_unitario, descuento,
    CASE lower(trim(canal_venta))
         WHEN 'web' THEN 'Web'
         WHEN 'app' THEN 'App'
         ELSE 'Marketplace' END AS canal_venta,
    costo_envio
  FROM ventas
)
SELECT
  id_pedido, fecha, id_cliente, id_producto, cantidad,
  precio_unitario, descuento, canal_venta,
  COALESCE(costo_envio,
           AVG(costo_envio) OVER (PARTITION BY substr(fecha, 1, 7))) AS costo_envio
FROM base
WHERE cantidad <= 10;
-- verificación 
SELECT COUNT(*) AS filas, MIN(fecha) AS desde, MAX(fecha) AS hasta
FROM ventas_limpias;
-- Pregunta 1: ¿cómo evolucionaron las ventas, la utilidad y el margen?
WITH detalle AS (
  SELECT
    substr(v.fecha, 1, 7) AS mes,
    CASE WHEN d.id_pedido IS NULL
         THEN v.cantidad * v.precio_unitario * (1 - v.descuento)
         ELSE 0 END AS venta,
    CASE WHEN d.id_pedido IS NULL
         THEN v.cantidad * p.costo_unitario
         ELSE 0 END AS costo,
    v.costo_envio AS envio
  FROM ventas_limpias v
  JOIN productos p ON p.id_producto = v.id_producto
  LEFT JOIN devoluciones d ON d.id_pedido = v.id_pedido
),
mensual AS (
  SELECT mes, SUM(venta) AS ventas,
         SUM(venta - costo - envio) AS utilidad_bruta
  FROM detalle
  GROUP BY mes
),
mkt AS (
  SELECT mes, SUM(inversion) AS marketing
  FROM marketing
  GROUP BY mes
)
SELECT
  m.mes,
  ROUND(m.ventas, 0) AS ventas,
  ROUND(m.utilidad_bruta - k.marketing, 0) AS utilidad,
  ROUND(100.0 * (m.utilidad_bruta - k.marketing) / m.ventas, 1) AS margen_pct
FROM mensual m
JOIN mkt k ON k.mes = m.mes
ORDER BY m.mes;
-- Pregunta 2: ¿dónde se pierde el margen?
SELECT
  p.categoria,
  substr(v.fecha, 1, 4) AS anio,
  ROUND(SUM(CASE WHEN d.id_pedido IS NULL
        THEN v.cantidad * v.precio_unitario * (1 - v.descuento)
        ELSE 0 END), 0) AS ventas,
  ROUND(100.0 * SUM(CASE WHEN d.id_pedido IS NULL
        THEN v.cantidad * (v.precio_unitario * (1 - v.descuento) - p.costo_unitario)
        ELSE 0 END - v.costo_envio)
      / SUM(CASE WHEN d.id_pedido IS NULL
        THEN v.cantidad * v.precio_unitario * (1 - v.descuento)
        ELSE 0 END), 1) AS margen_pct
FROM ventas_limpias v
JOIN productos p ON p.id_producto = v.id_producto
LEFT JOIN devoluciones d ON d.id_pedido = v.id_pedido
WHERE substr(v.fecha, 6, 2) BETWEEN '06' AND '11'
GROUP BY p.categoria, anio
ORDER BY p.categoria, anio;
-- Descuento?
SELECT
  v.canal_venta,
  substr(v.fecha, 1, 4) AS anio,
  ROUND(100.0 * AVG(v.descuento), 1) AS descuento_prom_pct
FROM ventas_limpias v
WHERE substr(v.fecha, 6, 2) BETWEEN '06' AND '11'
GROUP BY v.canal_venta, anio
ORDER BY v.canal_venta, anio;
-- descuento extra?
SELECT
  CASE WHEN p.categoria = 'Calzado' THEN 'Calzado' ELSE 'Resto' END AS grupo,
  substr(v.fecha, 1, 4) AS anio,
  ROUND(100.0 * AVG(v.descuento), 1) AS descuento_prom_pct
FROM ventas_limpias v
JOIN productos p ON p.id_producto = v.id_producto
WHERE substr(v.fecha, 6, 2) BETWEEN '06' AND '11'
GROUP BY grupo, anio
ORDER BY grupo, anio;
-- Pregunta 4: ¿qué peso tienen las devoluciones y los envíos?
SELECT
  CASE WHEN p.categoria = 'Calzado' THEN 'Calzado' ELSE 'Resto' END AS grupo,
  substr(v.fecha, 1, 4) AS anio,
  COUNT(*) AS pedidos,
  COUNT(d.id_pedido) AS devueltos,
  ROUND(100.0 * COUNT(d.id_pedido) / COUNT(*), 1) AS devolucion_pct,
  ROUND(AVG(v.costo_envio), 2) AS envio_promedio
FROM ventas_limpias v
JOIN productos p ON p.id_producto = v.id_producto
LEFT JOIN devoluciones d ON d.id_pedido = v.id_pedido
WHERE substr(v.fecha, 6, 2) BETWEEN '06' AND '11'
GROUP BY grupo, anio
ORDER BY grupo, anio;
-- Por qué devuelven calzado?
SELECT
  d.motivo,
  substr(v.fecha, 1, 4) AS anio,
  COUNT(*) AS devoluciones
FROM ventas_limpias v
JOIN productos p ON p.id_producto = v.id_producto
JOIN devoluciones d ON d.id_pedido = v.id_pedido
WHERE p.categoria = 'Calzado'
  AND substr(v.fecha, 6, 2) BETWEEN '06' AND '11'
GROUP BY d.motivo, anio
ORDER BY d.motivo, anio;
--Pregunta 5: ¿qué canales de marketing son rentables?
WITH ganancia AS (
  SELECT c.canal_adquisicion AS canal,
         substr(v.fecha, 1, 4) AS anio,
         SUM(CASE WHEN d.id_pedido IS NULL
             THEN v.cantidad * (v.precio_unitario * (1 - v.descuento) - p.costo_unitario)
             ELSE 0 END - v.costo_envio) AS ganancia
  FROM ventas_limpias v
  JOIN clientes c ON c.id_cliente = v.id_cliente
  JOIN productos p ON p.id_producto = v.id_producto
  LEFT JOIN devoluciones d ON d.id_pedido = v.id_pedido
  WHERE substr(v.fecha, 6, 2) BETWEEN '06' AND '11'
  GROUP BY 1, 2
),
gasto AS (
  SELECT canal, substr(mes, 1, 4) AS anio, SUM(inversion) AS inversion
  FROM marketing
  WHERE substr(mes, 6, 2) BETWEEN '06' AND '11'
  GROUP BY 1, 2
)
SELECT g.canal, g.anio,
       ROUND(g.ganancia) AS ganancia,
       ROUND(COALESCE(m.inversion, 0)) AS inversion,
       ROUND(g.ganancia - COALESCE(m.inversion, 0)) AS resultado
FROM ganancia g
LEFT JOIN gasto m ON m.canal = g.canal AND m.anio = g.anio
ORDER BY g.canal, g.anio;
--pregunta 6: ¿qué tres acciones le propondrías a la gerencia?
WITH base AS (
  SELECT v.*, p.categoria, p.costo_unitario,
         d.id_pedido IS NOT NULL AS devuelto
  FROM ventas_limpias v
  JOIN productos p ON p.id_producto = v.id_producto
  LEFT JOIN devoluciones d ON d.id_pedido = v.id_pedido
  WHERE v.fecha BETWEEN '2026-06-01' AND '2026-11-30'
),
acciones AS (
  SELECT '1. Redes sociales al gasto de 2025' AS accion,
         SUM(CASE WHEN substr(mes, 1, 4) = '2026'
                  THEN inversion ELSE -inversion END) AS recuperable
  FROM marketing
  WHERE canal = 'Redes sociales'
    AND substr(mes, 6, 2) BETWEEN '06' AND '11'

  UNION ALL

  SELECT '2. Descuento Marketplace al 9 %',
         SUM(cantidad * precio_unitario * (descuento - 0.09))
  FROM base
  WHERE canal_venta = 'Marketplace' AND devuelto = 0

  UNION ALL

  SELECT '3. Mitad de devoluciones de Calzado',
         0.5 * SUM(cantidad * (precio_unitario * (1 - descuento) - costo_unitario))
  FROM base
  WHERE categoria = 'Calzado' AND devuelto = 1
)
SELECT accion, ROUND(recuperable) AS recuperable
FROM acciones;