"""Vista del Modulo 4: Nucleo de Establecimientos y Direcciones.

Pestanas: Consultar | Alta | Actualizar | Direcciones y giros | Validar existencia
La bitacora de este modulo se consulta en el modulo externo Bitacoras.
- Consultar: vista con JOIN multiples, filtros, baja controlada y reactivacion.
- Alta: valida llaves foraneas en el procedimiento (actividad, localidad,
  asentamiento, tipo de vialidad) y crea direccion + establecimiento juntos.
Prueba independiente:  python -m views.modulo4_establecimientos
"""
import tkinter as tk
from tkinter import messagebox

import customtkinter as ctk

from dao import establecimiento_dao as dao
from dao import geografia_dao as geo
from dao.base import SiaccError
from utils.ui import boton, campo, llenar, menu, seleccion, tabla, titulo

PERSONAL = ["0 a 5 personas", "6 a 10 personas", "11 a 30 personas", "31 a 50 personas",
            "51 a 100 personas", "101 a 250 personas", "251 y más personas"]
TODAS = "(todas)"
TODOS = "(todos)"


def _codigo(opcion):
    return opcion.split(" - ")[0].strip() if opcion else ""


class ConsultaTab:
    def __init__(self, master, entidades, al_editar):
        self.al_editar = al_editar
        filtros = ctk.CTkFrame(master)
        filtros.pack(fill="x", padx=10, pady=(10, 5))
        self.texto = campo(filtros, "Nombre o CLEE:", 0, 0, 200)
        self.entidad, _ = menu(filtros, "Entidad:", 0, 2, [TODAS] + entidades, 220)
        self.estatus, _ = menu(filtros, "Estatus:", 0, 4, [TODOS, "ALTA", "BAJA"], 100)
        barra = ctk.CTkFrame(filtros, fg_color="transparent")
        barra.grid(row=0, column=6, padx=10)
        boton(barra, "Buscar", self.cargar)

        botones = ctk.CTkFrame(master, fg_color="transparent")
        botones.pack(fill="x", padx=10, pady=5)
        boton(botones, "Editar seleccionado", self.editar)
        boton(botones, "Dar de baja", self.baja, "rojo")
        boton(botones, "Reactivar", self.reactivar, "verde")
        ctk.CTkLabel(botones, text=f"(máx. {dao.LIMITE_RESULTADOS} filas, más recientes primero)").pack(
            side="left", padx=8)

        columnas = ("ID", "CLEE", "Nombre", "Código", "Actividad", "Domicilio", "Asentamiento",
                    "C.P.", "Localidad", "Municipio", "Entidad", "Estatus")
        anchos = (70, 200, 220, 60, 220, 200, 100, 55, 140, 140, 150, 60)
        cont, self.arbol = tabla(master, columnas, anchos)
        cont.pack(fill="both", expand=True, padx=10, pady=(5, 10))
        self.cargar()

    def cargar(self):
        ent = self.entidad.get()
        est = self.estatus.get()
        try:
            llenar(self.arbol, dao.buscar_establecimientos(
                self.texto.get(), None if ent == TODAS else _codigo(ent), None if est == TODOS else est))
        except SiaccError as e:
            messagebox.showerror("Error", str(e))

    def _id(self):
        fila = seleccion(self.arbol)
        if not fila:
            messagebox.showwarning("Establecimientos", "Selecciona un establecimiento de la tabla.")
            return None
        return int(fila[0]), fila[2]

    def editar(self):
        datos = self._id()
        if datos:
            self.al_editar(datos[0])

    def baja(self):
        datos = self._id()
        if not datos:
            return
        if not messagebox.askyesno("Baja controlada",
                                   f"¿Dar de BAJA a '{datos[1]}'?\nNo se borra: cambia su estatus a BAJA."):
            return
        try:
            dao.baja_establecimiento(datos[0])
            messagebox.showinfo("Baja", "Establecimiento dado de BAJA.")
            self.cargar()
        except SiaccError as e:
            messagebox.showerror("No se pudo dar de baja", str(e))

    def reactivar(self):
        datos = self._id()
        if not datos:
            return
        try:
            dao.reactivar_establecimiento(datos[0])
            messagebox.showinfo("Reactivar", "Establecimiento reactivado (ALTA).")
            self.cargar()
        except SiaccError as e:
            messagebox.showerror("No se pudo reactivar", str(e))


class AltaTab:
    def __init__(self, master, entidades, al_guardar):
        self.al_guardar = al_guardar
        f = ctk.CTkScrollableFrame(master)
        f.pack(fill="both", expand=True, padx=10, pady=10)

        ctk.CTkLabel(f, text="Datos del establecimiento", font=("Segoe UI", 14, "bold")).grid(
            row=0, column=0, columnspan=4, sticky="w", padx=5, pady=(5, 0))
        self.clee = campo(f, "CLEE*:", 1, 0, 260)
        self.nombre = campo(f, "Nombre*:", 1, 2, 300)
        self.razon = campo(f, "Razón social:", 2, 0, 260)
        self.actividad = campo(f, "Código actividad* (6 díg.):", 2, 2, 100)
        self.personal, _ = menu(f, "Personal ocupado:", 3, 0, PERSONAL, 200)
        self.tipo_unidad, _ = menu(f, "Tipo de unidad:", 3, 2, ["Fijo", "Semifijo"], 120)
        self.telefono = campo(f, "Teléfono:", 4, 0, 200)
        self.correo = campo(f, "Correo:", 4, 2, 300)

        ctk.CTkLabel(f, text="Dirección", font=("Segoe UI", 14, "bold")).grid(
            row=5, column=0, columnspan=4, sticky="w", padx=5, pady=(12, 0))
        self.entidad, _ = menu(f, "Entidad*:", 6, 0, entidades, 260, self.cambio_entidad)
        self.municipio, self.menu_mun = menu(f, "Municipio*:", 6, 2, [""], 260, self.cambio_municipio)
        self.localidad, self.menu_loc = menu(f, "Localidad*:", 7, 0, [""], 260)
        try:
            self.asentamientos = {n: i for i, n in dao.listar_asentamientos()}
            self.tipos = {n: i for i, n in dao.listar_tipos_vialidad()}
        except SiaccError as e:
            messagebox.showerror("Error", str(e))
            self.asentamientos, self.tipos = {}, {}
        self.asentamiento, _ = menu(f, "Asentamiento*:", 7, 2, list(self.asentamientos), 200)
        if "COLONIA" in self.asentamientos:
            self.asentamiento.set("COLONIA")
        self.tipo_vialidad, _ = menu(f, "Tipo de vialidad:", 8, 0, list(self.tipos), 200)
        if "CALLE" in self.tipos:
            self.tipo_vialidad.set("CALLE")
        self.calle = campo(f, "Calle*:", 8, 2, 300)
        self.numero = campo(f, "Número exterior:", 9, 0, 100)
        self.cp = campo(f, "Código postal:", 9, 2, 100)

        botones = ctk.CTkFrame(f, fg_color="transparent")
        botones.grid(row=10, column=0, columnspan=4, sticky="w", padx=5, pady=12)
        boton(botones, "Guardar establecimiento", self.guardar, "verde")
        boton(botones, "Limpiar", self.limpiar, "gris")
        ctk.CTkLabel(f, text="* obligatorio. Se valida que existan la actividad, la localidad, "
                             "el asentamiento y el tipo de vialidad.").grid(
            row=11, column=0, columnspan=4, sticky="w", padx=5)

        self.localidades = {}
        self.cambio_entidad(self.entidad.get())

    def cambio_entidad(self, valor):
        try:
            municipios = [f"{c} - {n}" for c, n in geo.listar_municipios(_codigo(valor))]
        except SiaccError as e:
            messagebox.showerror("Error", str(e))
            return
        self.menu_mun.configure(values=municipios or [""])
        self.municipio.set(municipios[0] if municipios else "")
        self.cambio_municipio(self.municipio.get())

    def cambio_municipio(self, valor):
        try:
            filas = geo.listar_localidades(_codigo(self.entidad.get()), _codigo(valor))
        except SiaccError as e:
            messagebox.showerror("Error", str(e))
            return
        self.localidades = {f"{c} - {n}": i for i, c, n in filas}
        opciones = list(self.localidades) or [""]
        self.menu_loc.configure(values=opciones)
        self.localidad.set(opciones[0])

    def limpiar(self):
        for v in (self.clee, self.nombre, self.razon, self.actividad, self.telefono, self.correo,
                  self.calle, self.numero, self.cp):
            v.set("")

    def guardar(self):
        if not self.localidades.get(self.localidad.get()):
            messagebox.showwarning("Alta", "Elige una localidad.")
            return
        datos = {
            "clee": self.clee.get(), "nombre": self.nombre.get(), "razon_social": self.razon.get(),
            "codigo_actividad": self.actividad.get(), "personal_ocupado": self.personal.get(),
            "telefono": self.telefono.get(), "correo": self.correo.get(),
            "tipo_unidad": self.tipo_unidad.get(),
            "id_localidad": self.localidades.get(self.localidad.get()),
            "id_asentamiento": self.asentamientos.get(self.asentamiento.get()),
            "codigo_postal": self.cp.get(), "numero_exterior": self.numero.get(),
            "id_tipo_vialidad": self.tipos.get(self.tipo_vialidad.get()),
            "nombre_vialidad": self.calle.get(),
        }
        try:
            nuevo = dao.alta_establecimiento(datos)
            messagebox.showinfo("Alta", f"Establecimiento guardado con ID {nuevo}.")
            self.limpiar()
            self.al_guardar()
        except SiaccError as e:
            messagebox.showerror("No se pudo guardar", str(e))


class ActualizarTab:
    def __init__(self, master, al_guardar):
        self.al_guardar = al_guardar
        f = ctk.CTkFrame(master)
        f.pack(fill="x", padx=10, pady=10)
        ctk.CTkLabel(f, text="Selecciona un establecimiento en 'Consultar' y presiona "
                             "'Editar seleccionado', o escribe su ID y presiona Cargar.").grid(
            row=0, column=0, columnspan=4, sticky="w", padx=5, pady=5)
        self.id = campo(f, "ID:", 1, 0, 120)
        barra = ctk.CTkFrame(f, fg_color="transparent")
        barra.grid(row=1, column=2, columnspan=2, sticky="w")
        boton(barra, "Cargar", self.cargar_id)
        self.clee_lbl = ctk.CTkLabel(f, text="CLEE: -   Estatus: -")
        self.clee_lbl.grid(row=2, column=0, columnspan=4, sticky="w", padx=5)
        self.nombre = campo(f, "Nombre*:", 3, 0, 300)
        self.razon = campo(f, "Razón social:", 3, 2, 260)
        self.actividad = campo(f, "Código actividad*:", 4, 0, 100)
        self.personal, _ = menu(f, "Personal ocupado:", 4, 2, PERSONAL, 200)
        self.telefono = campo(f, "Teléfono:", 5, 0, 200)
        self.correo = campo(f, "Correo:", 5, 2, 260)
        self.numero = campo(f, "Número exterior:", 6, 0, 100)
        self.cp = campo(f, "Código postal:", 6, 2, 100)
        botones = ctk.CTkFrame(master, fg_color="transparent")
        botones.pack(fill="x", padx=10, pady=5)
        boton(botones, "Guardar cambios", self.guardar, "verde")

    def cargar(self, id_establecimiento):
        try:
            fila = dao.obtener_establecimiento(id_establecimiento)
        except SiaccError as e:
            messagebox.showerror("Error", str(e))
            return
        if not fila:
            messagebox.showwarning("Actualizar", f"No existe el establecimiento {id_establecimiento}.")
            return
        (id_, clee, nombre, razon, actividad, personal, telefono, correo, cp, numero, estatus) = fila
        self.id.set(id_)
        self.clee_lbl.configure(text=f"CLEE: {clee}   Estatus: {estatus}")
        self.nombre.set(nombre or "")
        self.razon.set(razon or "")
        self.actividad.set(actividad or "")
        self.personal.set(personal or PERSONAL[0])
        self.telefono.set(telefono or "")
        self.correo.set(correo or "")
        self.cp.set(cp or "")
        self.numero.set(numero or "")

    def cargar_id(self):
        if not self.id.get().strip().isdigit():
            messagebox.showwarning("Actualizar", "Escribe un ID numérico.")
            return
        self.cargar(int(self.id.get().strip()))

    def guardar(self):
        if not self.id.get().strip().isdigit():
            messagebox.showwarning("Actualizar", "Primero carga un establecimiento.")
            return
        datos = {
            "nombre": self.nombre.get(), "razon_social": self.razon.get(),
            "codigo_actividad": self.actividad.get(), "personal_ocupado": self.personal.get(),
            "telefono": self.telefono.get(), "correo": self.correo.get(),
            "codigo_postal": self.cp.get(), "numero_exterior": self.numero.get(),
        }
        try:
            dao.actualizar_establecimiento(int(self.id.get()), datos)
            messagebox.showinfo("Actualizar", "Establecimiento actualizado.")
            self.cargar(int(self.id.get()))
            self.al_guardar()
        except SiaccError as e:
            messagebox.showerror("No se pudo actualizar", str(e))


class ValidarTab:
    """Validaciones de existencia con sp_m4_establecimiento_existe y sp_m4_direccion_existe."""

    def __init__(self, master):
        f = ctk.CTkFrame(master)
        f.pack(fill="x", padx=10, pady=10)
        ctk.CTkLabel(f, text="¿Existe el establecimiento?", font=("Segoe UI", 14, "bold")).grid(
            row=0, column=0, columnspan=4, sticky="w", padx=5, pady=(5, 0))
        self.clee = campo(f, "CLEE:", 1, 0, 300)
        b1 = ctk.CTkFrame(f, fg_color="transparent")
        b1.grid(row=1, column=2, sticky="w")
        boton(b1, "Validar CLEE", self.validar_clee, "verde")
        self.res_clee = ctk.CTkLabel(f, text="")
        self.res_clee.grid(row=2, column=0, columnspan=4, sticky="w", padx=5)

        ctk.CTkLabel(f, text="¿Existe la dirección?", font=("Segoe UI", 14, "bold")).grid(
            row=3, column=0, columnspan=4, sticky="w", padx=5, pady=(15, 0))
        self.id_dir = campo(f, "ID dirección:", 4, 0, 120)
        b2 = ctk.CTkFrame(f, fg_color="transparent")
        b2.grid(row=4, column=2, sticky="w")
        boton(b2, "Validar dirección", self.validar_direccion, "verde")
        self.res_dir = ctk.CTkLabel(f, text="")
        self.res_dir.grid(row=5, column=0, columnspan=4, sticky="w", padx=5, pady=(0, 10))

    def validar_clee(self):
        if not self.clee.get().strip():
            messagebox.showwarning("Validar", "Escribe una CLEE.")
            return
        try:
            existe, id_, estatus = dao.existe_establecimiento(self.clee.get())
        except SiaccError as e:
            messagebox.showerror("Error", str(e))
            return
        self.res_clee.configure(
            text=f"SÍ existe: ID {id_}, estatus {estatus}." if existe else "NO existe ningún establecimiento con esa CLEE.")

    def validar_direccion(self):
        if not self.id_dir.get().strip().isdigit():
            messagebox.showwarning("Validar", "Escribe un ID de dirección numérico.")
            return
        try:
            existe, usos = dao.existe_direccion(int(self.id_dir.get()))
        except SiaccError as e:
            messagebox.showerror("Error", str(e))
            return
        self.res_dir.configure(
            text=f"SÍ existe. La usan {usos} establecimiento(s)." if existe else "NO existe esa dirección.")


class ComplementosTab:
    """Direcciones sueltas y giros economicos (sp_direccion_* y sp_actividad_*)."""

    def __init__(self, master, entidades):
        f = ctk.CTkScrollableFrame(master)
        f.pack(fill="both", expand=True, padx=10, pady=10)

        # ---- Alta de direccion
        ctk.CTkLabel(f, text="Alta de dirección (sp_direccion_alta)", font=("Segoe UI", 14, "bold")).grid(
            row=0, column=0, columnspan=4, sticky="w", padx=5, pady=(5, 0))
        self.entidad, _ = menu(f, "Entidad*:", 1, 0, entidades, 260, self.cambio_entidad)
        self.municipio, self.menu_mun = menu(f, "Municipio*:", 1, 2, [""], 260, self.cambio_municipio)
        self.localidad, self.menu_loc = menu(f, "Localidad*:", 2, 0, [""], 260)
        try:
            self.asentamientos = {n: i for i, n in dao.listar_asentamientos()}
        except SiaccError as e:
            messagebox.showerror("Error", str(e))
            self.asentamientos = {}
        self.asentamiento, _ = menu(f, "Asentamiento*:", 2, 2, list(self.asentamientos), 200)
        if "COLONIA" in self.asentamientos:
            self.asentamiento.set("COLONIA")
        self.cp_alta = campo(f, "Código postal:", 3, 0, 100)
        self.numero_alta = campo(f, "Número exterior:", 3, 2, 100)
        b1 = ctk.CTkFrame(f, fg_color="transparent")
        b1.grid(row=4, column=0, columnspan=4, sticky="w", padx=5, pady=8)
        boton(b1, "Guardar dirección", self.alta_direccion, "verde")

        # ---- Actualizar direccion de un establecimiento
        ctk.CTkLabel(f, text="Actualizar dirección de un establecimiento (sp_direccion_actualizar)",
                     font=("Segoe UI", 14, "bold")).grid(
            row=5, column=0, columnspan=4, sticky="w", padx=5, pady=(14, 0))
        self.id_estab = campo(f, "ID establecimiento*:", 6, 0, 120)
        self.cp_act = campo(f, "Código postal:", 6, 2, 100)
        self.numero_act = campo(f, "Número exterior:", 7, 0, 100)
        b2 = ctk.CTkFrame(f, fg_color="transparent")
        b2.grid(row=7, column=2, columnspan=2, sticky="w", padx=5, pady=8)
        boton(b2, "Actualizar dirección", self.actualizar_direccion, "verde")
        ctk.CTkLabel(f, text="Un campo vacío conserva el valor anterior. No se modifica una dirección "
                             "compartida por varios locales ni un establecimiento en BAJA.").grid(
            row=8, column=0, columnspan=4, sticky="w", padx=5)

        # ---- Giros economicos
        ctk.CTkLabel(f, text="Giro económico (sp_actividad_alta / sp_actividad_actualizar)",
                     font=("Segoe UI", 14, "bold")).grid(
            row=9, column=0, columnspan=4, sticky="w", padx=5, pady=(14, 0))
        self.codigo = campo(f, "Código SCIAN* (6 díg.):", 10, 0, 100)
        self.nombre = campo(f, "Nombre del giro*:", 10, 2, 300)
        b3 = ctk.CTkFrame(f, fg_color="transparent")
        b3.grid(row=11, column=0, columnspan=4, sticky="w", padx=5, pady=8)
        boton(b3, "Agregar giro", self.alta_giro, "verde")
        boton(b3, "Actualizar giro", self.actualizar_giro)

        self.localidades = {}
        self.cambio_entidad(self.entidad.get())

    def cambio_entidad(self, valor):
        try:
            municipios = [f"{c} - {n}" for c, n in geo.listar_municipios(_codigo(valor))]
        except SiaccError as e:
            messagebox.showerror("Error", str(e))
            return
        self.menu_mun.configure(values=municipios or [""])
        self.municipio.set(municipios[0] if municipios else "")
        self.cambio_municipio(self.municipio.get())

    def cambio_municipio(self, valor):
        try:
            filas = geo.listar_localidades(_codigo(self.entidad.get()), _codigo(valor))
        except SiaccError as e:
            messagebox.showerror("Error", str(e))
            return
        self.localidades = {f"{c} - {n}": i for i, c, n in filas}
        opciones = list(self.localidades) or [""]
        self.menu_loc.configure(values=opciones)
        self.localidad.set(opciones[0])

    def alta_direccion(self):
        id_loc = self.localidades.get(self.localidad.get())
        if not id_loc:
            messagebox.showwarning("Dirección", "Elige una localidad.")
            return
        try:
            msg = dao.alta_direccion(id_loc, self.asentamientos.get(self.asentamiento.get()),
                                     self.cp_alta.get(), self.numero_alta.get())
            messagebox.showinfo("Dirección", msg)
            self.cp_alta.set("")
            self.numero_alta.set("")
        except SiaccError as e:
            messagebox.showerror("No se pudo guardar", str(e))

    def actualizar_direccion(self):
        if not self.id_estab.get().strip().isdigit():
            messagebox.showwarning("Dirección", "Escribe un ID de establecimiento numérico.")
            return
        try:
            msg = dao.actualizar_direccion(int(self.id_estab.get()), self.cp_act.get(),
                                           self.numero_act.get())
            messagebox.showinfo("Dirección", msg)
        except SiaccError as e:
            messagebox.showerror("No se pudo actualizar", str(e))

    def alta_giro(self):
        try:
            messagebox.showinfo("Giro", dao.alta_giro(self.codigo.get(), self.nombre.get()))
        except SiaccError as e:
            messagebox.showerror("No se pudo guardar", str(e))

    def actualizar_giro(self):
        try:
            messagebox.showinfo("Giro", dao.actualizar_giro(self.codigo.get(), self.nombre.get()))
        except SiaccError as e:
            messagebox.showerror("No se pudo actualizar", str(e))


class Modulo4Frame(ctk.CTkFrame):
    def __init__(self, master, **kwargs):
        super().__init__(master, **kwargs)
        titulo(self, "Módulo 4 · Establecimientos y Direcciones")
        try:
            entidades = [f"{c} - {n}" for c, n in geo.listar_entidades()]
        except SiaccError as e:
            messagebox.showerror("Error", str(e))
            entidades = [""]
        tabs = ctk.CTkTabview(self)
        tabs.pack(fill="both", expand=True, padx=10, pady=10)
        for nombre in ("Consultar", "Alta", "Actualizar", "Direcciones y giros", "Validar existencia"):
            tabs.add(nombre)

        def editar(id_establecimiento):
            self.actualizar.cargar(id_establecimiento)
            tabs.set("Actualizar")

        self.consulta = ConsultaTab(tabs.tab("Consultar"), entidades, editar)
        self.tabs = tabs
        self.alta = AltaTab(tabs.tab("Alta"), entidades, self.consulta.cargar)
        self.actualizar = ActualizarTab(tabs.tab("Actualizar"), self.consulta.cargar)
        self.complementos = ComplementosTab(tabs.tab("Direcciones y giros"), entidades)
        self.validar = ValidarTab(tabs.tab("Validar existencia"))


if __name__ == "__main__":
    ctk.set_appearance_mode("System")
    app = ctk.CTk()
    app.title("SIACC - Módulo 4: Establecimientos y Direcciones")
    app.geometry("1200x700")
    Modulo4Frame(app).pack(fill="both", expand=True)
    app.mainloop()
