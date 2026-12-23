-- Limpieza: duplicados, fechas, canales, envíos vacíos y cantidades atípicas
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
SELECT id_pedido, fecha, id_cliente, id_producto, cantidad,
       precio_unitario, descuento, canal_venta,
       COALESCE(costo_envio,
                AVG(costo_envio) OVER (PARTITION BY substr(fecha, 1, 7))) AS costo_envio
FROM base
WHERE cantidad <= 10;
