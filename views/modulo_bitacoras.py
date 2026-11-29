"""Vista del modulo externo: Bitacoras (CustomTkinter).

Pestanas: Infraestructura | Actividades | Establecimientos.
Solo consulta lo que registran los triggers; no modifica datos.
Prueba independiente:  python -m views.modulo_bitacoras
"""
from tkinter import messagebox

import customtkinter as ctk

from dao import bitacora_dao as dao
from dao.base import SiaccError
from utils.ui import boton, llenar, menu, tabla, titulo

TODAS = "(todas)"


class BitacoraTab:
    """Pestana generica: filtro por operacion, limite de filas y tabla de resultados."""

    def __init__(self, master, descripcion, columnas, anchos, operaciones, consulta):
        self.consulta = consulta
        barra = ctk.CTkFrame(master)
        barra.pack(fill="x", padx=10, pady=(10, 5))
        ctk.CTkLabel(barra, text=descripcion).grid(
            row=0, column=0, columnspan=7, sticky="w", padx=5, pady=(5, 0))
        self.operacion, _ = menu(barra, "Operación:", 1, 0, [TODAS] + list(operaciones), 120)
        self.limite, _ = menu(barra, "Mostrar:", 1, 2, [str(n) for n in dao.LIMITES], 90)
        self.limite.set("100")
        acciones = ctk.CTkFrame(barra, fg_color="transparent")
        acciones.grid(row=1, column=4, padx=10)
        boton(acciones, "Actualizar", self.cargar)
        self.contador = ctk.CTkLabel(barra, text="")
        self.contador.grid(row=1, column=5, padx=10)

        cont, self.arbol = tabla(master, columnas, anchos, alto=18)
        cont.pack(fill="both", expand=True, padx=10, pady=(5, 10))
        self.cargar()

    def cargar(self):
        op = self.operacion.get()
        try:
            filas = self.consulta(None if op == TODAS else op, int(self.limite.get()))
        except SiaccError as e:
            messagebox.showerror("Error", str(e))
            return
        llenar(self.arbol, filas)
        self.contador.configure(text=f"{len(filas)} movimiento(s), más recientes primero")


class BitacorasFrame(ctk.CTkFrame):
    def __init__(self, master, **kwargs):
        super().__init__(master, **kwargs)
        titulo(self, "Bitácoras · Auditoría del sistema")
        tabs = ctk.CTkTabview(self)
        tabs.pack(fill="both", expand=True, padx=10, pady=10)
        for nombre in ("Infraestructura", "Actividades", "Establecimientos"):
            tabs.add(nombre)

        self.infraestructura = BitacoraTab(
            tabs.tab("Infraestructura"),
            "Movimientos de tipo_vialidad, asentamiento y detalle_vialidad (módulo 2)",
            ("ID", "Tabla", "Operación", "ID registro", "Valor anterior", "Valor nuevo",
             "Usuario", "Fecha"),
            (50, 120, 80, 80, 260, 260, 130, 140),
            dao.OPERACIONES_INFRAESTRUCTURA, dao.listar_infraestructura)
        self.actividades = BitacoraTab(
            tabs.tab("Actividades"),
            "Movimientos de la tabla actividad (módulo 3)",
            ("ID", "Operación", "Código", "Nombre anterior", "Nombre nuevo", "Usuario", "Fecha"),
            (50, 80, 70, 300, 300, 130, 140),
            dao.OPERACIONES_ACTIVIDAD, dao.listar_actividad)
        self.establecimientos = BitacoraTab(
            tabs.tab("Establecimientos"),
            "Altas, cambios de nombre o giro, BAJA y REACTIVA de establecimiento (módulo 4)",
            ("ID", "Operación", "ID estab.", "CLEE", "Nombre", "Valor anterior", "Valor nuevo",
             "Usuario", "Fecha"),
            (50, 80, 80, 180, 180, 280, 280, 120, 140),
            dao.OPERACIONES_ESTABLECIMIENTO, dao.listar_establecimiento)

        self.tabs = tabs
        paginas = {"Infraestructura": self.infraestructura, "Actividades": self.actividades,
                   "Establecimientos": self.establecimientos}
        # Al entrar a una pestana se refresca: otro modulo pudo registrar movimientos
        tabs.configure(command=lambda: paginas[tabs.get()].cargar())


if __name__ == "__main__":
    ctk.set_appearance_mode("System")
    ctk.set_default_color_theme("blue")
    app = ctk.CTk()
    app.title("SIACC - Bitácoras")
    app.geometry("1200x700")
    BitacorasFrame(app).pack(fill="both", expand=True)
    app.mainloop()
