import customtkinter as ctk
from mysql.connector import Error

from config.db import conectar, desconectar
from views.modulo1_geografia import Modulo1Frame
from views.modulo2_infraestructura import Modulo2Frame
from views.modulo3_actividad import Modulo3Frame
from views.modulo4_establecimientos import Modulo4Frame
from views.modulo_bitacoras import BitacorasFrame

MODULOS = [
    ("1 · Geografía", Modulo1Frame),
    ("2 · Infraestructura urbana", Modulo2Frame),
    ("3 · Actividad económica", Modulo3Frame),
    ("4 · Establecimientos", Modulo4Frame),
]

# Modulo externo: no pertenece a los 4 modulos numerados, se muestra aparte en el menu
EXTERNOS = [
    ("Bitácoras", BitacorasFrame),
]

COLOR_MODULO = ("#1F6AA5", "#14375E")      # normal, seleccionado
COLOR_EXTERNO = ("#6A1B9A", "#38006B")


def estado_conexion():
    """Verificación rápida al arrancar."""
    try:
        conn = conectar()
        estado = f"Conectado a\n{conn.database}" if conn.is_connected() else "Sin conexión"
        desconectar(conn)
        return estado, True
    except Error as e:
        return f"Sin conexión:\n{getattr(e, 'msg', e)}", False


class App(ctk.CTk):
    def __init__(self):
        super().__init__()
        self.title("Sistema_SIACC - DENUE INEGI")
        self.geometry("1280x720")
        self.actual = None

        menu = ctk.CTkFrame(self, width=210, corner_radius=0)
        menu.pack(side="left", fill="y")
        ctk.CTkLabel(menu, text="SIACC", font=("Segoe UI", 26, "bold")).pack(pady=(20, 0))
        ctk.CTkLabel(menu, text="DENUE · INEGI", font=("Segoe UI", 12)).pack(pady=(0, 20))

        self.botones = []
        for texto, clase in MODULOS:
            b = ctk.CTkButton(menu, text=texto, width=180, height=44, anchor="w",
                              command=lambda c=clase, t=texto: self.abrir(c, t))
            b.pack(padx=15, pady=6)
            self.botones.append((texto, b, COLOR_MODULO))

        ctk.CTkFrame(menu, height=2, fg_color="gray").pack(fill="x", padx=15, pady=(12, 4))
        ctk.CTkLabel(menu, text="MÓDULO EXTERNO", font=("Segoe UI", 10, "bold")).pack()
        for texto, clase in EXTERNOS:
            b = ctk.CTkButton(menu, text=texto, width=180, height=44, anchor="w",
                              fg_color=COLOR_EXTERNO[0], hover_color=COLOR_EXTERNO[1],
                              command=lambda c=clase, t=texto: self.abrir(c, t))
            b.pack(padx=15, pady=6)
            self.botones.append((texto, b, COLOR_EXTERNO))

        estado, ok = estado_conexion()
        ctk.CTkLabel(menu, text=estado, text_color="#2E7D32" if ok else "#B71C1C",
                     font=("Segoe UI", 11), justify="left").pack(side="bottom", pady=15)

        self.contenido = ctk.CTkFrame(self, corner_radius=0, fg_color="transparent")
        self.contenido.pack(side="left", fill="both", expand=True)
        self.bienvenida = ctk.CTkLabel(
            self.contenido,
            text="Sistema Integral de Automatización y Consulta Comercial\n\n"
                 "Elige un módulo en el menú de la izquierda.",
            font=("Segoe UI", 18))
        self.bienvenida.pack(expand=True)
        if not ok:
            for _, b, _ in self.botones:
                b.configure(state="disabled")

    def abrir(self, clase, texto):
        if self.actual is not None:
            self.actual.destroy()
        self.bienvenida.pack_forget()
        for t, b, color in self.botones:
            b.configure(fg_color=(color[0] if t != texto else color[1]))
        self.actual = clase(self.contenido)
        self.actual.pack(fill="both", expand=True)


def iniciar_app():
    ctk.set_appearance_mode("System")
    ctk.set_default_color_theme("blue")
    App().mainloop()


if __name__ == "__main__":
    iniciar_app()
