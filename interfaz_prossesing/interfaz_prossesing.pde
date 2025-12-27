import processing.serial.*;
import java.text.SimpleDateFormat;
import java.util.Date;

Serial myPort;
String data;
float temperatura = 0;
float humedad = 0;

int maxPoints = 50;
ArrayList<Float> tempHist = new ArrayList<Float>();
ArrayList<Float> humHist = new ArrayList<Float>();

PrintWriter output;

void setup() {
  size(800, 600);
  // Cambia "COM3" por tu puerto real
  myPort = new Serial(this, "COM4", 9600);
  myPort.bufferUntil('\n');

  // Crear archivo CSV
  String filename = "historico_dht11.csv";
  output = createWriter(filename);
  output.println("Fecha,Hora,Temperatura,Humedad");
}

void draw() {
  background(30);
  fill(255);
  textSize(20);
  text("Temperatura: " + nf(temperatura, 1, 1) + " °C", 50, 40);
  text("Humedad: " + nf(humedad, 1, 1) + " %", 50, 70);

  // Graficar temperatura
  stroke(0, 200, 255);
  noFill();
  beginShape();
  for (int i = 0; i < tempHist.size(); i++) {
    float x = map(i, 0, maxPoints, 50, width - 50);
    float y = map(tempHist.get(i), 0, 50, height/2, 100);
    vertex(x, y);
  }
  endShape();

  // Graficar humedad
  stroke(255, 150, 0);
  noFill();
  beginShape();
  for (int i = 0; i < humHist.size(); i++) {
    float x = map(i, 0, maxPoints, 50, width - 50);
    float y = map(humHist.get(i), 0, 100, height - 50, height/2 + 100);
    vertex(x, y);
  }
  endShape();

  // Etiquetas
  fill(0,200,255);
  text("Temperatura", width-200, 40);
  fill(255,150,0);
  text("Humedad", width-200, 70);
}

void serialEvent(Serial p) {
  data = p.readStringUntil('\n');
  if (data != null) {
    data = trim(data);
    String[] valores = split(data, ',');
    if (valores.length == 2) {
      try {
        temperatura = float(valores[0]);
        humedad = float(valores[1]);

        // Guardar histórico en memoria
        tempHist.add(temperatura);
        humHist.add(humedad);
        if (tempHist.size() > maxPoints) tempHist.remove(0);
        if (humHist.size() > maxPoints) humHist.remove(0);

        // Obtener fecha y hora actuales
        String fecha = new SimpleDateFormat("yyyy-MM-dd").format(new Date());
        String hora = new SimpleDateFormat("HH:mm:ss").format(new Date());

        // Guardar en CSV
        output.println(fecha + "," + hora + "," + temperatura + "," + humedad);
        output.flush();

      } catch (Exception e) {
        println("Error al convertir datos: " + data);
      }
    }
  }
}

// Cuando cierres Processing, guarda el archivo correctamente
void exit() {
  output.flush();
  output.close();
  super.exit();
}
