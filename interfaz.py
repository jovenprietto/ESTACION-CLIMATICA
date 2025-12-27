import serial
import matplotlib.pyplot as plt
import matplotlib.animation as animation
from datetime import datetime
import csv
import os

# ---------- CONFIGURACIÓN ----------
PUERTO = "COM16"   # Cambia según tu PC: COMx en Windows, /dev/ttyUSB0 en Linux
BAUDIOS = 9600
CSV_FILE = "historico_clima.csv"
# -----------------------------------

# Conectar al Arduino
arduino = serial.Serial(PUERTO, BAUDIOS)

# Inicializar CSV si no existe
if not os.path.isfile(CSV_FILE):
    with open(CSV_FILE, "w", newline="") as f:
        writer = csv.writer(f)
        writer.writerow(["Fecha", "Temperatura", "Humedad"])

# Listas en memoria para graficar
fechas = []
temperaturas = []
humedades = []

fig, (ax1, ax2) = plt.subplots(2, 1)

def animate(i):
    global fechas, temperaturas, humedades

    try:
        if arduino.in_waiting > 0:
            # Leer dos líneas seguidas: temp y humedad
            temp_line = arduino.readline().decode().strip()
            hum_line = arduino.readline().decode().strip()

            # Convertir a float
            t = float(temp_line)
            h = float(hum_line)

            # Guardar datos con timestamp (día-mes-año hora:min:seg)
            ahora = datetime.now().strftime("%d-%m-%Y %H:%M:%S")
            fechas.append(ahora)
            temperaturas.append(t)
            humedades.append(h)

            # Guardar en CSV
            with open(CSV_FILE, "a", newline="") as f:
                writer = csv.writer(f)
                writer.writerow([ahora, t, h])

            # Limitar memoria (últimos 20 puntos)
            fechas = fechas[-20:]
            temperaturas = temperaturas[-20:]
            humedades = humedades[-20:]

            # ---- GRAFICAR ----
            ax1.clear()
            ax2.clear()

            ax1.plot(fechas, temperaturas, '-o', label=f"Temperatura: {t:.1f}°C")
            ax1.legend(loc="upper left")
            ax1.set_xticklabels(fechas, rotation=45, ha="right")
            ax1.set_ylabel("°C")

            ax2.plot(fechas, humedades, '-o', label=f"Humedad: {h:.1f}%", color="orange")
            ax2.legend(loc="upper left")
            ax2.set_xticklabels(fechas, rotation=45, ha="right")
            ax2.set_ylabel("%")

    except Exception as e:
        print("Error:", e)

ani = animation.FuncAnimation(fig, animate, interval=2000)
plt.tight_layout()
plt.show()
