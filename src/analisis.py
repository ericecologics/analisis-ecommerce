from pathlib import Path
import sqlite3
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import pandas as pd

raiz = Path(__file__).resolve().parent.parent
con = sqlite3.connect(raiz / "ecommerce.db")
con.executescript((raiz / "sql" / "vista_limpia.sql").read_text(encoding="utf-8"))

df = pd.read_sql("""
    SELECT substr(v.fecha, 1, 7) AS mes, p.categoria, v.canal_venta, v.descuento,
           v.cantidad, v.precio_unitario, p.costo_unitario, v.costo_envio,
           d.id_pedido IS NOT NULL AS devuelto
    FROM ventas_limpias v
    JOIN productos p ON p.id_producto = v.id_producto
    LEFT JOIN devoluciones d ON d.id_pedido = v.id_pedido
""", con)
marketing = pd.read_sql("SELECT mes, SUM(inversion) AS inversion FROM marketing GROUP BY mes", con)
con.close()

vendido = 1 - df.devuelto
df["venta"] = df.cantidad * df.precio_unitario * (1 - df.descuento) * vendido
df["ganancia"] = df.venta - df.cantidad * df.costo_unitario * vendido - df.costo_envio

mensual = df.groupby("mes")[["venta", "ganancia"]].sum().join(marketing.set_index("mes"))
mensual["margen"] = 100 * (mensual.ganancia - mensual.inversion) / mensual.venta

# Periodo comparable: junio a noviembre
comp = df[df.mes.str[5:].between("06", "11")].assign(anio=lambda x: x.mes.str[:4])
descuento = 100 * comp.pivot_table(index="canal_venta", columns="anio", values="descuento")
devolucion = 100 * comp.pivot_table(index="categoria", columns="anio", values="devuelto")


def guardar(datos, tipo, titulo, eje, archivo):
    ax = datos.plot(kind=tipo, figsize=(10, 5), title=titulo, rot=45)
    ax.set_ylabel(eje)
    ax.set_xlabel("")
    plt.tight_layout()
    plt.savefig(raiz / "images" / archivo, dpi=150)
    plt.close()


guardar(mensual.margen, "line", "Margen mensual", "%", "margen_mensual.png")
guardar(descuento, "bar", "Descuento promedio por canal (jun-nov)", "%", "descuento_canal.png")
guardar(devolucion, "bar", "Devoluciones por categoría (jun-nov)", "%", "devoluciones.png")
print(mensual.round(1))
print("Gráficos guardados en images/")
