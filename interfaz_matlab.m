% Configura el puerto COM correcto
puerto = "COM4";  
baud = 9600;

s = serialport(puerto, baud);

% Inicializar variables
temperatura = [];
humedad = [];
tiempo = [];
fechas = [];

% Nombre del archivo para guardar el histórico
archivoCSV = "historico_datos.csv";

% Crear archivo CSV con encabezado si no existe
if ~isfile(archivoCSV)
    encabezado = {"FechaHora", "Tiempo(s)", "Temperatura(°C)", "Humedad(%)"};
    writecell(encabezado, archivoCSV);
end

figure;
tiledlayout(2,1);

ax1 = nexttile;
ax2 = nexttile;

tInicio = tic;  % Marca el tiempo de inicio

while true
    try
        % Leer línea del puerto serial
        data = readline(s);
        valores = str2double(split(strtrim(data), " "));
        
        if numel(valores) == 2
            t = valores(1);
            h = valores(2);

            % Guardar histórico en variables
            temperatura(end+1) = t;
            humedad(end+1) = h;
            tiempoActual = toc(tInicio);
            tiempo(end+1) = tiempoActual;

            fechaHoraActual = datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss');
            fechas{end+1} = char(fechaHoraActual);

            % Graficar en tiempo real
            plot(ax1, tiempo, temperatura, '-o');
            title(ax1, "Temperatura (°C)");
            ylabel(ax1, "°C");
            xlabel(ax1, "Tiempo (s)");

            plot(ax2, tiempo, humedad, '-o', 'Color', 'r');
            title(ax2, "Humedad (%)");
            ylabel(ax2, "%");
            xlabel(ax2, "Tiempo (s)");

            drawnow;

            % Guardar en CSV con fecha y hora
            nuevaFila = {char(fechaHoraActual), tiempoActual, t, h};
            writecell(nuevaFila, archivoCSV, 'WriteMode', 'append');
        end
    catch ME
        % Ignorar errores de lectura
        disp("Error leyendo datos: " + ME.message);
    end
end


