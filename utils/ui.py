"""Componentes de interfaz reutilizables (CustomTkinter + ttk)."""
import tkinter as tk
from tkinter import ttk

import customtkinter as ctk


def tabla(master, columnas, anchos, alto=14):
    """Crea un Treeview con barras de desplazamiento. Devuelve (contenedor, arbol)."""
    contenedor = ctk.CTkFrame(master)
    arbol = ttk.Treeview(contenedor, columns=columnas, show="headings", height=alto)
    for col, ancho in zip(columnas, anchos):
        arbol.heading(col, text=col)
        arbol.column(col, width=ancho, anchor="w")
    barra_y = ttk.Scrollbar(contenedor, orient="vertical", command=arbol.yview)
    barra_x = ttk.Scrollbar(contenedor, orient="horizontal", command=arbol.xview)
    arbol.configure(yscrollcommand=barra_y.set, xscrollcommand=barra_x.set)
    arbol.grid(row=0, column=0, sticky="nsew")
    barra_y.grid(row=0, column=1, sticky="ns")
    barra_x.grid(row=1, column=0, sticky="ew")
    contenedor.grid_rowconfigure(0, weight=1)
    contenedor.grid_columnconfigure(0, weight=1)
    return contenedor, arbol


def llenar(arbol, filas):
    arbol.delete(*arbol.get_children())
    for fila in filas:
        arbol.insert("", "end", values=["" if v is None else v for v in fila])


def seleccion(arbol):
    """Valores de la fila seleccionada, o None."""
    sel = arbol.selection()
    return arbol.item(sel[0], "values") if sel else None


def campo(master, texto, fila, columna, ancho=180, variable=None):
    """Etiqueta + caja de texto en una cuadricula. Devuelve la StringVar."""
    variable = variable or tk.StringVar()
    ctk.CTkLabel(master, text=texto).grid(row=fila, column=columna, padx=5, pady=4, sticky="e")
    ctk.CTkEntry(master, textvariable=variable, width=ancho).grid(
        row=fila, column=columna + 1, padx=5, pady=4, sticky="w")
    return variable


def menu(master, texto, fila, columna, valores, ancho=200, comando=None):
    """Etiqueta + lista desplegable. Devuelve (StringVar, CTkOptionMenu)."""
    variable = tk.StringVar(value=valores[0] if valores else "")
    ctk.CTkLabel(master, text=texto).grid(row=fila, column=columna, padx=5, pady=4, sticky="e")
    opcion = ctk.CTkOptionMenu(master, variable=variable, values=valores or [""], width=ancho,
                               command=comando, dynamic_resizing=False)
    opcion.grid(row=fila, column=columna + 1, padx=5, pady=4, sticky="w")
    return variable, opcion


def boton(master, texto, comando, color=None):
    kwargs = {}
    if color == "rojo":
        kwargs = {"fg_color": "#B71C1C", "hover_color": "#7F0000"}
    elif color == "gris":
        kwargs = {"fg_color": "gray"}
    elif color == "verde":
        kwargs = {"fg_color": "#2E7D32", "hover_color": "#1B5E20"}
    b = ctk.CTkButton(master, text=texto, command=comando, **kwargs)
    b.pack(side="left", padx=4)
    return b


def titulo(master, texto):
    ctk.CTkLabel(master, text=texto, font=("Segoe UI", 18, "bold")).pack(
        anchor="w", padx=10, pady=(10, 0))
