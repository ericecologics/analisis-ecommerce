from pathlib import Path
import sqlite3
import pandas as pd

raiz = Path(__file__).resolve().parent.parent
hojas = pd.read_excel(raiz / "data" / "caso_ecommerce.xlsx", sheet_name=None)
con = sqlite3.connect(raiz / "ecommerce.db")

for nombre in ["Ventas", "Productos", "Clientes", "Devoluciones", "Marketing"]:
    df = hojas[nombre]
    # Las fechas se guardan como texto; los errores se conservan para limpiarlos
    for col in [c for c in df.columns if c.startswith("fecha")]:
        df[col] = df[col].map(lambda x: x if isinstance(x, str) else x.strftime("%Y-%m-%d"))
    df.to_sql(nombre.lower(), con, if_exists="replace", index=False)
    print(f"{nombre.lower()}: {len(df)} filas")

con.close()
print("Base de datos creada: ecommerce.db")
