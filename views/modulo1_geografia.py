"""Vista del Modulo 1: Geografia y Territorialidad (CustomTkinter).

Pestanas: Entidades | Municipios | Localidades (consultas BETWEEN + CRUD de localidad).
Prueba independiente:  python -m views.modulo1_geografia
"""
import tkinter as tk
from tkinter import messagebox

import customtkinter as ctk

from dao import geografia_dao as dao
from dao.base import SiaccError
from utils.ui import boton, campo, llenar, menu, seleccion, tabla, titulo


def _codigo(opcion):
    """'30 - Veracruz' -> '30'"""
    return opcion.split(" - ")[0].strip() if opcion else ""


class EntidadesTab:
    def __init__(self, master):
        filtros = ctk.CTkFrame(master)
        filtros.pack(fill="x", padx=10, pady=(10, 5))
        ctk.CTkLabel(filtros, text="Clave de entidad BETWEEN").grid(row=0, column=0, padx=5)
        self.desde = campo(filtros, "desde:", 0, 1, 60, tk.StringVar(value="01"))
        self.hasta = campo(filtros, "hasta:", 0, 3, 60, tk.StringVar(value="32"))
        barra = ctk.CTkFrame(filtros, fg_color="transparent")
        barra.grid(row=0, column=5, padx=10)
        boton(barra, "Buscar", self.cargar)

        cont, self.arbol = tabla(master, ("Clave", "Entidad", "Municipios", "Localidades"),
                                 (70, 320, 100, 100))
        cont.pack(fill="both", expand=True, padx=10, pady=(5, 10))
        self.cargar()

    def cargar(self):
        try:
            llenar(self.arbol, dao.entidades_rango(self.desde.get().strip(), self.hasta.get().strip()))
        except SiaccError as e:
            messagebox.showerror("Error", str(e))


class MunicipiosTab:
    def __init__(self, master, entidades):
        filtros = ctk.CTkFrame(master)
        filtros.pack(fill="x", padx=10, pady=(10, 5))
        self.entidad, _ = menu(filtros, "Entidad:", 0, 0, entidades, 260)
        ctk.CTkLabel(filtros, text="Clave municipio BETWEEN").grid(row=0, column=2, padx=5)
        self.desde = campo(filtros, "desde:", 0, 3, 60, tk.StringVar(value="001"))
        self.hasta = campo(filtros, "hasta:", 0, 5, 60, tk.StringVar(value="999"))
        barra = ctk.CTkFrame(filtros, fg_color="transparent")
        barra.grid(row=0, column=7, padx=10)
        boton(barra, "Buscar", self.cargar)

        cont, self.arbol = tabla(master, ("Entidad", "Clave", "Municipio", "Localidades"),
                                 (70, 70, 320, 100))
        cont.pack(fill="both", expand=True, padx=10, pady=(5, 10))
        self.cargar()

    def cargar(self):
        try:
            llenar(self.arbol, dao.municipios_rango(_codigo(self.entidad.get()),
                                                    self.desde.get().strip(), self.hasta.get().strip()))
        except SiaccError as e:
            messagebox.showerror("Error", str(e))


class LocalidadesTab:
    def __init__(self, master, entidades):
        filtros = ctk.CTkFrame(master)
        filtros.pack(fill="x", padx=10, pady=(10, 5))
        self.entidad, _ = menu(filtros, "Entidad:", 0, 0, entidades, 240, self.cambio_entidad)
        self.municipio, self.menu_mun = menu(filtros, "Municipio:", 0, 2, [""], 240)
        ctk.CTkLabel(filtros, text="Clave localidad BETWEEN").grid(row=1, column=0, padx=5)
        self.desde = campo(filtros, "desde:", 1, 1, 70, tk.StringVar(value="0001"))
        self.hasta = campo(filtros, "hasta:", 1, 3, 70, tk.StringVar(value="9999"))
        barra = ctk.CTkFrame(filtros, fg_color="transparent")
        barra.grid(row=1, column=5, padx=10)
        boton(barra, "Buscar", self.cargar)

        form = ctk.CTkFrame(master)
        form.pack(fill="x", padx=10, pady=5)
        self.var_id = tk.StringVar()
        ctk.CTkLabel(form, text="ID:").grid(row=0, column=0, padx=5)
        ctk.CTkEntry(form, textvariable=self.var_id, width=70, state="disabled").grid(row=0, column=1)
        self.clave = campo(form, "Clave localidad (4 dígitos):", 0, 2, 70)
        self.nombre = campo(form, "Nombre:", 0, 4, 260)
        botones = ctk.CTkFrame(master, fg_color="transparent")
        botones.pack(fill="x", padx=10, pady=5)
        boton(botones, "Agregar", self.agregar)
        boton(botones, "Modificar nombre", self.modificar)
        boton(botones, "Eliminar", self.eliminar, "rojo")
        boton(botones, "Limpiar", self.limpiar, "gris")

        cont, self.arbol = tabla(master, ("ID", "Ent.", "Mun.", "Clave", "Localidad", "Direcciones"),
                                 (70, 50, 50, 60, 320, 100), alto=10)
        cont.pack(fill="both", expand=True, padx=10, pady=(5, 10))
        self.arbol.bind("<<TreeviewSelect>>", self.al_seleccionar)
        self.cambio_entidad(self.entidad.get())

    def cambio_entidad(self, valor):
        try:
            municipios = [f"{c} - {n}" for c, n in dao.listar_municipios(_codigo(valor))]
        except SiaccError as e:
            messagebox.showerror("Error", str(e))
            return
        self.menu_mun.configure(values=municipios or [""])
        self.municipio.set(municipios[0] if municipios else "")
        self.cargar()

    def cargar(self):
        try:
            llenar(self.arbol, dao.localidades_rango(
                _codigo(self.entidad.get()), _codigo(self.municipio.get()),
                self.desde.get().strip(), self.hasta.get().strip()))
        except SiaccError as e:
            messagebox.showerror("Error", str(e))

    def limpiar(self):
        for v in (self.var_id, self.clave, self.nombre):
            v.set("")
        self.arbol.selection_remove(self.arbol.selection())

    def al_seleccionar(self, _e=None):
        fila = seleccion(self.arbol)
        if fila:
            self.var_id.set(fila[0])
            self.clave.set(fila[3])
            self.nombre.set(fila[4])

    def agregar(self):
        try:
            nuevo = dao.alta_localidad(_codigo(self.entidad.get()), _codigo(self.municipio.get()),
                                       self.clave.get(), self.nombre.get())
            messagebox.showinfo("Alta", f"Localidad agregada con ID {nuevo}.")
            self.limpiar()
            self.cargar()
        except SiaccError as e:
            messagebox.showerror("No se pudo agregar", str(e))

    def modificar(self):
        if not self.var_id.get():
            messagebox.showwarning("Modificar", "Selecciona una localidad de la tabla.")
            return
        try:
            dao.modificar_localidad(int(self.var_id.get()), self.nombre.get())
            messagebox.showinfo("Modificar", "Localidad actualizada.")
            self.cargar()
        except SiaccError as e:
            messagebox.showerror("No se pudo modificar", str(e))

    def eliminar(self):
        if not self.var_id.get():
            messagebox.showwarning("Eliminar", "Selecciona una localidad de la tabla.")
            return
        if not messagebox.askyesno("Eliminar", f"¿Eliminar la localidad ID {self.var_id.get()}?"):
            return
        try:
            dao.eliminar_localidad(int(self.var_id.get()))
            messagebox.showinfo("Eliminar", "Localidad eliminada.")
            self.limpiar()
            self.cargar()
        except SiaccError as e:
            messagebox.showerror("No se pudo eliminar", str(e))


class Modulo1Frame(ctk.CTkFrame):
    def __init__(self, master, **kwargs):
        super().__init__(master, **kwargs)
        titulo(self, "Módulo 1 · Geografía y Territorialidad")
        try:
            entidades = [f"{c} - {n}" for c, n in dao.listar_entidades()]
        except SiaccError as e:
            messagebox.showerror("Error", str(e))
            entidades = [""]
        tabs = ctk.CTkTabview(self)
        tabs.pack(fill="both", expand=True, padx=10, pady=10)
        for nombre in ("Entidades", "Municipios", "Localidades"):
            tabs.add(nombre)
        self.tabs = tabs
        self.entidades = EntidadesTab(tabs.tab("Entidades"))
        self.municipios = MunicipiosTab(tabs.tab("Municipios"), entidades)
        self.localidades = LocalidadesTab(tabs.tab("Localidades"), entidades)


if __name__ == "__main__":
    ctk.set_appearance_mode("System")
    app = ctk.CTk()
    app.title("SIACC - Módulo 1: Geografía y Territorialidad")
    app.geometry("1150x650")
    Modulo1Frame(app).pack(fill="both", expand=True)
    app.mainloop()
