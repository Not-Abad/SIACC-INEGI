"""Vista del Modulo 3: Clasificacion Economica (actividad).

Todas las operaciones usan procedimientos almacenados (dao/actividad_dao.py).
La bitacora de actividad se consulta en el modulo externo Bitacoras.
Prueba independiente:  python -m views.modulo3_actividad
"""
import tkinter as tk
from tkinter import messagebox

import customtkinter as ctk

from dao import actividad_dao as dao
from dao.base import SiaccError
from utils.ui import boton, campo, llenar, seleccion, tabla, titulo


class ActividadesTab:
    def __init__(self, master):
        form = ctk.CTkFrame(master)
        form.pack(fill="x", padx=10, pady=(10, 5))
        self.codigo = campo(form, "Código SCIAN (6 dígitos):", 0, 0, 90)
        self.nombre = campo(form, "Nombre del giro:", 0, 2, 420)

        botones = ctk.CTkFrame(master, fg_color="transparent")
        botones.pack(fill="x", padx=10, pady=5)
        boton(botones, "Agregar", self.agregar)
        boton(botones, "Actualizar", self.actualizar)
        boton(botones, "Eliminar", self.eliminar, "rojo")
        boton(botones, "¿Existe el código?", self.validar, "verde")
        boton(botones, "Limpiar", self.limpiar, "gris")

        filtros = ctk.CTkFrame(master)
        filtros.pack(fill="x", padx=10, pady=5)
        self.texto = campo(filtros, "Buscar nombre:", 0, 0, 200)
        ctk.CTkLabel(filtros, text="Código BETWEEN").grid(row=0, column=2, padx=5)
        self.desde = campo(filtros, "desde:", 0, 3, 80)
        self.hasta = campo(filtros, "hasta:", 0, 5, 80)
        barra = ctk.CTkFrame(filtros, fg_color="transparent")
        barra.grid(row=0, column=7, padx=10)
        boton(barra, "Buscar", self.cargar)

        cont, self.arbol = tabla(master, ("Código", "Actividad económica", "Establecimientos"),
                                 (90, 560, 120))
        cont.pack(fill="both", expand=True, padx=10, pady=(5, 10))
        self.arbol.bind("<<TreeviewSelect>>", self.al_seleccionar)
        self.cargar()

    def cargar(self):
        try:
            llenar(self.arbol, dao.consultar_actividades(
                self.texto.get(), self.desde.get(), self.hasta.get()))
        except SiaccError as e:
            messagebox.showerror("Error", str(e))

    def limpiar(self):
        self.codigo.set("")
        self.nombre.set("")
        self.arbol.selection_remove(self.arbol.selection())

    def al_seleccionar(self, _e=None):
        fila = seleccion(self.arbol)
        if fila:
            self.codigo.set(fila[0])
            self.nombre.set(fila[1])

    def validar(self):
        try:
            existe = dao.existe_actividad(self.codigo.get())
            messagebox.showinfo("Validación", f"El código {self.codigo.get().strip()} "
                                              f"{'SÍ existe' if existe else 'NO existe'} en el catálogo.")
        except SiaccError as e:
            messagebox.showerror("Error", str(e))

    def agregar(self):
        try:
            dao.alta_actividad(self.codigo.get(), self.nombre.get())
            messagebox.showinfo("Alta", "Actividad agregada.")
            self.texto.set("")
            self.desde.set(self.codigo.get().strip())
            self.hasta.set(self.codigo.get().strip())
            self.cargar()
        except SiaccError as e:
            messagebox.showerror("No se pudo agregar", str(e))

    def actualizar(self):
        try:
            dao.actualizar_actividad(self.codigo.get(), self.nombre.get())
            messagebox.showinfo("Actualizar", "Actividad actualizada.")
            self.cargar()
        except SiaccError as e:
            messagebox.showerror("No se pudo actualizar", str(e))

    def eliminar(self):
        if not self.codigo.get().strip():
            messagebox.showwarning("Eliminar", "Selecciona una actividad de la tabla.")
            return
        if not messagebox.askyesno("Eliminar", f"¿Eliminar la actividad {self.codigo.get()}?"):
            return
        try:
            dao.eliminar_actividad(self.codigo.get())
            messagebox.showinfo("Eliminar", "Actividad eliminada.")
            self.limpiar()
            self.cargar()
        except SiaccError as e:
            messagebox.showerror("No se pudo eliminar", str(e))


class Modulo3Frame(ctk.CTkFrame):
    def __init__(self, master, **kwargs):
        super().__init__(master, **kwargs)
        titulo(self, "Módulo 3 · Clasificación Económica")
        tabs = ctk.CTkTabview(self)
        tabs.pack(fill="both", expand=True, padx=10, pady=10)
        tabs.add("Actividades")
        self.tabs = tabs
        self.actividades = ActividadesTab(tabs.tab("Actividades"))


if __name__ == "__main__":
    ctk.set_appearance_mode("System")
    app = ctk.CTk()
    app.title("SIACC - Módulo 3: Clasificación Económica")
    app.geometry("1150x650")
    Modulo3Frame(app).pack(fill="both", expand=True)
    app.mainloop()
