/*
 * ============================================================
 *  FIRMWARE ESP32 — Control+ IoT Access Control (v2)
 *  Módulo Scanner: GM65 (comunicación serial UART)
 *  Backend: ASP.NET Core (.NET 10) → backend/iot-api
 *    - GET  /health
 *    - GET  /api/Ping
 *    - POST /api/accesos/heartbeat
 *    - POST /api/accesos/validar
 * ============================================================
 *
 *  Conexiones ESP32 <-> GM65:
 *    ESP32 GPIO16 (RX2) <- GM65 TX
 *    ESP32 GPIO17 (TX2) -> GM65 RX
 *    ESP32 5V           -> GM65 VCC
 *    ESP32 GND          -> GM65 GND
 *
 *  Conexiones ESP32 <-> Indicadores:
 *    GPIO 25 -> LED Verde  (acceso concedido)
 *    GPIO 26 -> LED Rojo   (acceso denegado / error)
 *    GPIO 27 -> Buzzer     (feedback auditivo)
 *    GPIO 33 -> LED Azul   (estado WiFi + servidor online)
 *    RELAY_PIN (-1 por defecto, opcional) -> Relevador / Torniquete
 *
 *  Conexiones ESP32 <-> Pantalla LCD 16x2 I2C (HW-61):
 *    ESP32 GPIO21 (D21) -> LCD SDA
 *    ESP32 GPIO22 (D22) -> LCD SCL
 *    ESP32 VIN (5V)     -> LCD VCC
 *    ESP32 GND          -> LCD GND
 *
 *  Serial Monitor: 115200 baud
 *  GM65 UART:      9600 baud (autodetección fallback 115200)
 * ============================================================
 */

// Habilitar / deshabilitar soporte de pantalla LCD 16x2 I2C y teclado matricial 4x4
#define LCD_ENABLED             true
#define KEYPAD_ENABLED          true

#include <Arduino.h>
#include <WiFi.h>
#include <WiFiClient.h>
#include <WiFiClientSecure.h>
#include <HTTPClient.h>
#include <ArduinoJson.h>
#include <ctype.h>
#if LCD_ENABLED
#include <Wire.h>
#include <LiquidCrystal_I2C.h>
#endif
#if KEYPAD_ENABLED
#include <Keypad.h>
#endif

// ===================== CONFIGURACIÓN WiFi =====================
const char* WIFI_SSID     = "CHroNet_73AF";                   // <- Cambia esto
const char* WIFI_PASSWORD = "G74RczvZPd";              // <- Cambia esto

// ===================== CONFIGURACIÓN SERVIDOR =================
// AWS EC2 (BackendIO): http://3.232.18.95:6500 (sin barra diagonal final)
const char* SERVER_URL              = "http://3.232.18.95:6500";
const char* ENDPOINT_HEALTH         = "/health";
const char* ENDPOINT_PING           = "/api/Ping";
const char* ENDPOINT_VALIDAR        = "/api/accesos/validar";
const char* ENDPOINT_HEARTBEAT      = "/api/accesos/heartbeat";
const char* ENDPOINT_INICIAR_CLASE  = "/api/accesos/clase/iniciar";
const char* ENDPOINT_CERRAR_CLASE   = "/api/accesos/clase/cerrar";
const char* ENDPOINT_ASISTENCIA_MAT = "/api/accesos/asistencia-matricula";

// Clave maestra (IoT__ApiKey) o clave individual del lector (SHA-256 en public.dispositivos_iot.api_key_hash)
const char* API_KEY            = "1MVygQCU1K1D3mWMlLvjiwnZQOZoDL+nd+lMYqUtySja9H0ljiNkKumsQcmgoWtv";

// Código registrado en public.dispositivos_iot.codigo_dispositivo (ej. "ESP32-PUERTA-01")
// Si aún no registras el dispositivo en BD, puedes dejarlo en "" para operar solo con ZONE_ID y clave maestra.
const char* DEVICE_CODE        = "ESP32-PUERTA-01";
const bool  SEND_DEVICE_AUTH_HEADER = true;                  // Envía header X-Device-Code cuando DEVICE_CODE no está vacío

// ===================== CONFIGURACIÓN ZONA / MODO ==============
// UUID, código o nombre en public.zones (ej. "puerta-principal" o "Z-NORTE")
const char* ZONE_ID                = "puerta-principal";
const bool  SEGUNDA_PASADA_DEFAULT = false;                  // Cambiar a true solo en lectores dedicados a 2da pasada de lista

// ===================== PINES HARDWARE =========================
#define GM65_RX_PIN       16    // ESP32 RX2 <- GM65 TX
#define GM65_TX_PIN       17    // ESP32 TX2 -> GM65 RX
#define GM65_BAUD         9600  // Baudrate estándar del GM65

#define LED_VERDE         25
#define LED_ROJO          26
#define BUZZER_PIN        27
#define LED_ESTADO        33    // LED azul de estado

// Polaridad y tipo de carga conectada en D25 (Verde) y D26 (Rojo):
// - LEDs 5 mm con resistencia 220Ω: INDICADOR_ACTIVE_HIGH = true,  INDICADOR_ES_RELE = false
// - Módulo Relé 2 canales común:    INDICADOR_ACTIVE_HIGH = false, INDICADOR_ES_RELE = true
#define INDICADOR_ACTIVE_HIGH   true
#define INDICADOR_ES_RELE       false

// true  = Modo semáforo: foco ROJO encendido en reposo ("Alto"), cambia a VERDE al acreditar
// false = Ambos apagados en reposo; solo enciende VERDE o ROJO tras escanear un QR
#define MODO_SEMAFORO_REPOSO    false

// Relevador opcional para chapa / torniquete (-1 = deshabilitado)
#define RELAY_PIN         -1
#define RELAY_ACTIVE_HIGH true
#define RELAY_PULSE_MS    1500

// ===================== TIEMPOS Y LÍMITES ======================
#define WIFI_TIMEOUT_MS         15000UL
#define WIFI_RECONNECT_DELAY_MS 5000UL
#define HTTP_CONNECT_TIMEOUT_MS 4000
#define HTTP_TIMEOUT_MS         8000
#define HEARTBEAT_INTERVAL_MS   30000UL
#define QR_COOLDOWN_MS          2000UL
#define FOCO_VERDE_MS           3000UL
#define FOCO_ROJO_MS            2500UL
#define FOCO_REBOTE_MS          1200UL
#define DEBOUNCE_MS             3500UL  // >= IoT__AntiBounceSeconds (3 s)
#define GM65_IDLE_FLUSH_MS      150UL
#define MAX_QR_LEN              256     // [MaxLength(256)] en AccessRequest.CodigoQr

// ===================== PANTALLA LCD 16x2 I2C (HW-61) ==========
// Requiere librería: "LiquidCrystal I2C" (Frank de Brabander) en Arduino IDE.
// Si no hay pantalla conectada, el ESP32 detecta su ausencia y sigue operando normal.
#define LCD_SDA_PIN             21    // Pin D21 (lado derecho)
#define LCD_SCL_PIN             22    // Pin D22 (lado derecho)
#define LCD_COLS                16
#define LCD_ROWS                2
#define LCD_I2C_ADDR_OVERRIDE   0x00  // 0x00 = autodetectar (0x27, 0x3F o escaneo 0x20-0x3F)

// ===================== TECLADO MATRICIAL 4x4 ==================
// Requiere librería: "Keypad" (Mark Stanley, Alexander Brevig) en Arduino IDE.
// Conexión (izq -> der visto de frente):
//   F1..F4 -> D32, D14, D13, D4
//   C1..C4 -> D23, D15, D18, D5  (C2 en D15; D19 queda libre)
#define KEYPAD_ROWS             4
#define KEYPAD_COLS             4
#define KEYPAD_TIMEOUT_MS       25000UL
#define MAX_INPUT_TECLADO       16
#define FOCO_AVISO_MS           2000UL

// ===================== TIPOS DE DATOS =========================
// Declarados antes de los prototipos para compatibilidad con el preprocesador Arduino/PlatformIO.
enum EstadoValidacion {
  RESULTADO_CONCEDIDO,
  RESULTADO_DENEGADO,
  RESULTADO_REBOTE,
  RESULTADO_ERROR_AUTH,
  RESULTADO_RATE_LIMIT,
  RESULTADO_ENDPOINT_NO_DEPLOY,
  RESULTADO_ERROR_SERVIDOR
};

enum EstadoTeclado {
  TECLADO_REPOSO,
  TECLADO_INGRESO_PROFE,
  TECLADO_INGRESO_ALUMNO,
  TECLADO_CERRAR_CLASE
};

struct QrPayload {
  String codigoQr;
  String alumnoId;
  bool tieneSegundaPasada;
  bool segundaPasada;
};

struct ValidacionResultado {
  EstadoValidacion estado;
  int httpCode;
  String mensaje;
  String tipo;
  String categoria;
  String motivo;
  String alumnoNombre;
  String estadoAsistencia;
  // Inicio de clase por escaneo del QR dinamico del profesor (sin pulsar [A])
  String accion;
  String claseId;
  String reservacionId;
  String materia;
  String grupo;
  String salon;
  String profesor;
  int duracionMin;
};

struct ClaseInicioResultado {
  EstadoValidacion estado;
  int httpCode;
  String mensaje;
  String motivo;
  String accion;
  String claseId;
  String reservacionId;
  String materia;
  String grupo;
  String salon;
  String profesor;
  int duracionMin;
};

// ===================== VARIABLES GLOBALES =====================
WiFiClient plainClient;
WiFiClientSecure secureClient;

String ultimoQrLeido = "";
unsigned long ultimaLecturaMs = 0;
unsigned long ultimoHeartbeatMs = 0;
bool servidorOnline = false;

String bufferSerial = "";
unsigned long ultimoByteGM65Ms = 0;
unsigned long ultimoReporteGM65 = 0;
unsigned long bytesRecibidosGM65 = 0;
unsigned long gm65BaudActivo = GM65_BAUD;

unsigned long contadorEscaneos = 0;
unsigned long contadorAccesos = 0;
unsigned long contadorDenegados = 0;
unsigned long contadorRebotes = 0;
unsigned long contadorErrores = 0;

bool indicadorActivo = false;
unsigned long indicadorApagarEnMs = 0;

#if LCD_ENABLED
LiquidCrystal_I2C* lcd = nullptr;
#endif
bool lcdDisponible = false;
uint8_t lcdDireccionI2c = 0x00;
String lcdUltimaLinea1 = "";
String lcdUltimaLinea2 = "";

#if KEYPAD_ENABLED
byte keypadPinesFilas[KEYPAD_ROWS] = {32, 14, 13, 4};   // F1..F4
byte keypadPinesCols[KEYPAD_COLS]  = {23, 15, 18, 5};   // C1..C4 (C2 = D15)
char keypadMapa[KEYPAD_ROWS][KEYPAD_COLS] = {
  {'1', '2', '3', 'A'},
  {'4', '5', '6', 'B'},
  {'7', '8', '9', 'C'},
  {'*', '0', '#', 'D'}
};
Keypad teclado4x4 = Keypad(
  makeKeymap(keypadMapa),
  keypadPinesFilas,
  keypadPinesCols,
  KEYPAD_ROWS,
  KEYPAD_COLS
);
#endif

bool claseActiva = false;
String claseActivaId = "";
String claseActivaReservacionId = "";
String claseActivaMateria = "";
String claseActivaGrupo = "";
bool claseActivaSegundaPasada = false;
unsigned long claseActivaExpiraMs = 0;

// Clase recien finalizada: durante CLASE_FINALIZADA_MS los escaneos de alumno se envian con su claseId para que el
// servidor responda "La clase ya termino" y el LCD muestre ACCESO DENEGADO / CLASE FINALIZADA.
#define CLASE_FINALIZADA_MS 120000UL
String claseFinalizadaId = "";
unsigned long claseFinalizadaHastaMs = 0;

EstadoTeclado estadoTeclado = TECLADO_REPOSO;
String bufferTeclado = "";
unsigned long ultimaTeclaMs = 0;

// ===================== PROTOTIPOS =============================
bool esUrlHttps(const String& url);
bool iniciarHttp(HTTPClient& http, const String& url);
void agregarHeadersAuth(HTTPClient& http);
void conectarWiFi();
bool verificarSaludServidor();
bool enviarHeartbeatDispositivo();
bool sincronizarEstadoServidor();
bool verificarRedAntesDeEnvio();
bool esUuidValido(const String& s);
QrPayload parsearCargaQr(const String& raw);
bool ejecutarPostJson(const char* endpoint, JsonDocument& doc, int& httpCodeOut, JsonDocument& respDocOut, EstadoValidacion& errEstadoOut, String& msgOut);
bool manejarFalloComunHttp(EstadoValidacion est, int httpCode);
ValidacionResultado validarQrEnServidor(const QrPayload& payload);
ClaseInicioResultado iniciarClaseEnServidor(const String& numeroEmpleado, const String& codigoQr);
ValidacionResultado cerrarClaseEnServidor(const String& claseId, const String& numeroEmpleado, const String& codigoQr);
ValidacionResultado registrarAsistenciaMatriculaEnServidor(const String& matricula);
void ejecutarInicioClase(const String& numeroEmpleado, const String& codigoQr);
void activarClase(const String& claseId, const String& reservacionId, const String& materia,
                  const String& grupo, const String& profesor, int duracionMin, bool enCurso = false);
void limpiarClaseActiva();
void mostrarClaseCerrada();
bool enVentanaClaseFinalizada();
void indicarClaseFinalizadaDenegada();
void aplicarAccionProfesor(const String& accion, const String& claseId, const String& reservacionId,
                           const String& materia, const String& grupo, const String& profesor, int duracionMin);
void mostrarRechazoInicioClase(const String& motivo);
bool esRespuestaInicioClase(const ValidacionResultado& res);
void ejecutarCierreClase(const String& numeroEmpleado, const String& codigoQr);
void ejecutarAsistenciaMatricula(const String& matricula);
void verificarExpiracionClase();
void inicializarTeclado();
void procesarTeclado();
String formatearBufferLcd(const String& buf);
String leerQrGM65();
void limpiarBufferGM65();
void diagnosticarGM65();
uint8_t detectarDireccionLcdI2c();
void inicializarLcd();
String sanitizarTextoLcd(const String& texto);
String formatearLineaLcd(const String& texto, bool centrar);
void mostrarLcd(const String& linea1, const String& linea2, bool centrar = true);
void mostrarLcdEstadoReposo();
int nivelIndicador(bool encender);
void setIndicadoresVerdeRojo(bool verdeOn, bool rojoOn);
void inicializarIndicadores();
void aplicarEstadoReposo();
void actualizarTemporizadorIndicadores();
void activarRelevador();
void indicarAccesoConcedido(const String& tipo, const String& categoria, const String& alumno = "", const String& estadoAsistencia = "");
void indicarReboteLector(const String& detalle = "", const String& titulo = "\x02 YA REGISTRADO");
bool esEsperaSalida(const String& mensaje);
void indicarAccesoDenegado(const String& motivo, const String& categoria = "");
void indicarAvisoTemporal(const String& linea1, const String& linea2, bool enRojo = true);
void indicarError();
void indicarErrorConMensaje(const String& linea1, const String& linea2);
void beep(int duracionMs, int cantidad);
void apagarIndicadores();
String obtenerUptime();

// =============================================================
//                          SETUP
// =============================================================
void setup() {
  Serial.begin(115200);
  delay(400);

  Serial.println();
  Serial.println("=================================================================");
  Serial.println("      ESP32 QR ACCESS CONTROL v2 — Control+ IoT Backend          ");
  Serial.println("               Scanner: GM65 (UART) | Target: EC2                ");
  Serial.println("=================================================================");

  Serial.println("\n--- INFORMACION DE HARDWARE ---");
  Serial.printf("Chip:          ESP32 Rev %d | %d MHz\n", ESP.getChipRevision(), ESP.getCpuFreqMHz());
  Serial.printf("Flash / Heap:  %d KB / %d bytes libres\n", ESP.getFlashChipSize() / 1024, ESP.getFreeHeap());
  Serial.printf("GM65 UART2:    RX=%d, TX=%d, Baud=%lu\n", GM65_RX_PIN, GM65_TX_PIN, gm65BaudActivo);

  inicializarIndicadores();
  inicializarLcd();
  inicializarTeclado();

  // Inicializar Serial2 para GM65
  Serial2.begin(GM65_BAUD, SERIAL_8N1, GM65_RX_PIN, GM65_TX_PIN);
  diagnosticarGM65();

  // Cliente HTTPS listo por si se cambia SERVER_URL a https:// con dominio/TLS
  secureClient.setInsecure();

  Serial.println("\n--- CONFIGURACION DE RED Y BACKEND ---");
  Serial.printf("WiFi SSID:     %s\n", WIFI_SSID);
  Serial.printf("Server URL:    %s (%s)\n", SERVER_URL, esUrlHttps(SERVER_URL) ? "HTTPS" : "HTTP");
  Serial.printf("Dispositivo:   %s\n", strlen(DEVICE_CODE) > 0 ? DEVICE_CODE : "(no configurado)");
  Serial.printf("Zona ID:       %s\n", ZONE_ID);

  mostrarLcd("CONTROL+ IOT", "CONECTANDO WIFI");
  conectarWiFi();

  Serial.println("\n[SERVIDOR] Sincronizando estado inicial con iot-api...");
  mostrarLcd("CONTROL+ IOT", "CONECTANDO API");
  servidorOnline = sincronizarEstadoServidor();
  ultimoHeartbeatMs = millis();

  if (servidorOnline) {
    digitalWrite(LED_ESTADO, HIGH);
    beep(100, 2);
  } else {
    digitalWrite(LED_ESTADO, LOW);
    indicarErrorConMensaje("SIN CONEXION", "SERVIDOR OFFLINE");
  }

  limpiarBufferGM65();
  aplicarEstadoReposo();

  Serial.println("\n=================================================================");
  Serial.println("  SISTEMA LISTO — Esperando códigos QR (USR_ / VIS_ / CLS_)");
  Serial.println("=================================================================\n");
}

// =============================================================
//                        LOOP PRINCIPAL
// =============================================================
void loop() {
  // 0. Temporizadores no-bloqueantes (focos/LEDs + expiración de clase activa + teclado 4x4)
  actualizarTemporizadorIndicadores();
  verificarExpiracionClase();
  procesarTeclado();

  // 1. Mantener conectividad WiFi
  if (WiFi.status() != WL_CONNECTED) {
    Serial.println("\n[WIFI] Conexión perdida. Intentando reconectar...");
    digitalWrite(LED_ESTADO, LOW);
    servidorOnline = false;
    mostrarLcd("SIN WIFI", "RECONECTANDO...");
    conectarWiFi();
    servidorOnline = sincronizarEstadoServidor();
    ultimoHeartbeatMs = millis();
    digitalWrite(LED_ESTADO, servidorOnline ? HIGH : LOW);
    if (!indicadorActivo) {
      mostrarLcdEstadoReposo();
    }
  }

  // 2. Salud + Heartbeat periódico cada 30s
  if (millis() - ultimoHeartbeatMs >= HEARTBEAT_INTERVAL_MS) {
    ultimoHeartbeatMs = millis();
    bool estabaOnline = servidorOnline;
    servidorOnline = sincronizarEstadoServidor();
    digitalWrite(LED_ESTADO, servidorOnline ? HIGH : LOW);
    if (!servidorOnline) {
      contadorErrores++;
    }
    if (!indicadorActivo && (servidorOnline != estabaOnline)) {
      mostrarLcdEstadoReposo();
    }
  }

  // 3. Monitoreo pasivo del puerto GM65 si no ha llegado nada todavía
  if (millis() - ultimoReporteGM65 >= 15000UL) {
    ultimoReporteGM65 = millis();
    if (bytesRecibidosGM65 == 0) {
      Serial.printf("[GM65] Esperando lecturas... (Uptime: %s, Baud: %lu)\n",
                    obtenerUptime().c_str(), gm65BaudActivo);
    }
  }

  // 4. Cooldown no-bloqueante entre escaneos y lectura del scanner GM65
  if (ultimaLecturaMs > 0 && (millis() - ultimaLecturaMs < QR_COOLDOWN_MS)) {
    limpiarBufferGM65();
    return;
  }

  String qrCrudo = leerQrGM65();
  if (qrCrudo.length() == 0) {
    return;
  }

  QrPayload payload = parsearCargaQr(qrCrudo);
  if (payload.codigoQr.length() == 0) {
    Serial.println("[GM65] Lectura vacía tras sanitizar, ignorando.");
    return;
  }

  // Si el profesor abrió flujo con [A] o [D] y prefirió escanear su QR en lugar de teclear
  if (estadoTeclado == TECLADO_INGRESO_PROFE) {
    estadoTeclado = TECLADO_REPOSO;
    bufferTeclado = "";
    ejecutarInicioClase("", payload.codigoQr);
    limpiarBufferGM65();
    ultimaLecturaMs = millis();
    return;
  }

  if (estadoTeclado == TECLADO_CERRAR_CLASE) {
    estadoTeclado = TECLADO_REPOSO;
    bufferTeclado = "";
    ejecutarCierreClase("", payload.codigoQr);
    limpiarBufferGM65();
    ultimaLecturaMs = millis();
    return;
  }

  if (estadoTeclado == TECLADO_INGRESO_ALUMNO) {
    estadoTeclado = TECLADO_REPOSO;
    bufferTeclado = "";
  }

  // Debounce local (>= AntiBounceSeconds del servidor)
  if (payload.codigoQr == ultimoQrLeido && (millis() - ultimaLecturaMs < DEBOUNCE_MS)) {
    Serial.println("[GM65] QR duplicado en ventana anti-rebote local, ignorando.");
    return;
  }

  ultimoQrLeido = payload.codigoQr;
  contadorEscaneos++;

  Serial.println("\n-----------------------------------------------------------------");
  Serial.printf("[QR #%lu] Código: %s (%d chars) | Heap: %d bytes\n",
                contadorEscaneos, payload.codigoQr.c_str(), payload.codigoQr.length(), ESP.getFreeHeap());
  if (payload.alumnoId.length() > 0) {
    Serial.printf("[QR] AlumnoId incluido: %s\n", payload.alumnoId.c_str());
  }

  if (!verificarRedAntesDeEnvio()) {
    limpiarBufferGM65();
    ultimaLecturaMs = millis();
    return;
  }

  mostrarLcd("VALIDANDO QR...", "ESPERE POR FAVOR");
  unsigned long inicioHttp = millis();
  ValidacionResultado res = validarQrEnServidor(payload);
  unsigned long tiempoHttp = millis() - inicioHttp;
  Serial.printf("[HTTP] Latencia: %lu ms | Status HTTP: %d\n", tiempoHttp, res.httpCode);

  switch (res.estado) {
    case RESULTADO_CONCEDIDO:
      contadorAccesos++;
      if (esRespuestaInicioClase(res)) {
        // QR dinamico del profesor: el servidor decide iniciar o cerrar la clase
        aplicarAccionProfesor(res.accion, res.claseId, res.reservacionId, res.materia, res.grupo,
                              res.profesor, res.duracionMin);
      } else {
        indicarAccesoConcedido(res.tipo, res.categoria, res.alumnoNombre, res.estadoAsistencia);
      }
      break;

    case RESULTADO_REBOTE:
      contadorRebotes++;
      if (res.categoria == "asistencia_clase" && esEsperaSalida(res.mensaje)) {
        indicarReboteLector("TERMINADO", "LA CLASE NO HA");
      } else {
        indicarReboteLector(res.categoria == "asistencia_clase" ? "PASE REPETIDO" : "");
      }
      break;

    case RESULTADO_DENEGADO:
      if (res.categoria == "inicio_clase") {
        mostrarRechazoInicioClase(res.motivo);  // ya cuenta el denegado
      } else if (enVentanaClaseFinalizada()) {
        contadorDenegados++;
        indicarClaseFinalizadaDenegada();
      } else {
        contadorDenegados++;
        indicarAccesoDenegado(res.motivo, res.categoria);
      }
      break;

    default:
      manejarFalloComunHttp(res.estado, res.httpCode);
      break;
  }

  Serial.printf("[STATS] Escaneos=%lu | OK=%lu | Denegados=%lu | Rebotes=%lu | Errores=%lu | Uptime=%s\n",
                contadorEscaneos, contadorAccesos, contadorDenegados, contadorRebotes,
                contadorErrores, obtenerUptime().c_str());
  Serial.println("-----------------------------------------------------------------");

  // Vaciado del buffer RX; el temporizador en loop() apaga el foco/LED tras FOCO_VERDE_MS / FOCO_ROJO_MS
  limpiarBufferGM65();
  ultimaLecturaMs = millis();
  Serial.println("[SISTEMA] Listo para el siguiente QR.\n");
}

// =============================================================
//                  TRANSPORTE HTTP / HTTPS
// =============================================================
bool esUrlHttps(const String& url) {
  String lower = url;
  lower.toLowerCase();
  return lower.startsWith("https://");
}

bool iniciarHttp(HTTPClient& http, const String& url) {
  http.setConnectTimeout(HTTP_CONNECT_TIMEOUT_MS);
  http.setTimeout(HTTP_TIMEOUT_MS);
  if (esUrlHttps(url)) {
    return http.begin(secureClient, url);
  }
  return http.begin(plainClient, url);
}

void agregarHeadersAuth(HTTPClient& http) {
  http.addHeader("X-Api-Key", API_KEY);
  if (SEND_DEVICE_AUTH_HEADER && strlen(DEVICE_CODE) > 0) {
    http.addHeader("X-Device-Code", DEVICE_CODE);
  }
}

// =============================================================
//                    CONEXIÓN WiFi
// =============================================================
void conectarWiFi() {
  Serial.printf("[WIFI] Conectando a '%s'...\n", WIFI_SSID);

  WiFi.persistent(false);
  WiFi.mode(WIFI_STA);
  WiFi.setAutoReconnect(true);
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);

  unsigned long inicioMs = millis();
  int intentos = 0;

  while (WiFi.status() != WL_CONNECTED) {
    digitalWrite(LED_ESTADO, !digitalRead(LED_ESTADO));
    delay(500);
    intentos++;

    if (millis() - inicioMs > WIFI_TIMEOUT_MS) {
      Serial.printf("[WIFI] Timeout (%d intentos). Reintentando en %lu s...\n",
                    intentos, WIFI_RECONNECT_DELAY_MS / 1000UL);
      digitalWrite(LED_ESTADO, LOW);
      WiFi.disconnect(false);
      delay(WIFI_RECONNECT_DELAY_MS);
      WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
      inicioMs = millis();
      intentos = 0;
    }
  }

  Serial.printf("[WIFI] Conectado | IP: %s | RSSI: %d dBm\n",
                WiFi.localIP().toString().c_str(), WiFi.RSSI());
  digitalWrite(LED_ESTADO, HIGH);
}

// =============================================================
//         SALUD (/health + /api/Ping) Y HEARTBEAT
// =============================================================
bool verificarSaludServidor() {
  if (WiFi.status() != WL_CONNECTED) {
    return false;
  }

  HTTPClient http;
  String healthUrl = String(SERVER_URL) + ENDPOINT_HEALTH;

  if (!iniciarHttp(http, healthUrl)) {
    Serial.printf("[HEALTH] No se pudo inicializar cliente HTTP para %s\n", healthUrl.c_str());
    return false;
  }

  int httpCode = http.GET();
  if (httpCode == 200) {
    String body = http.getString();
    http.end();
    Serial.printf("[HEALTH] OK (HTTP 200): %s\n", body.c_str());
    return true;
  }

  String body = httpCode > 0 ? http.getString() : http.errorToString(httpCode);
  http.end();
  Serial.printf("[HEALTH] Fallo (HTTP %d): %s\n", httpCode, body.c_str());

  // Diagnóstico secundario con /api/Ping (no toca PostgreSQL)
  HTTPClient pingHttp;
  String pingUrl = String(SERVER_URL) + ENDPOINT_PING;
  if (iniciarHttp(pingHttp, pingUrl)) {
    int pingCode = pingHttp.GET();
    String pingBody = pingCode > 0 ? pingHttp.getString() : pingHttp.errorToString(pingCode);
    pingHttp.end();
    if (pingCode == 200) {
      Serial.printf("[PING] iot-api responde (HTTP 200: %s), pero /health falló -> revisar conexión a PostgreSQL.\n",
                    pingBody.c_str());
    } else {
      Serial.printf("[PING] iot-api inaccesible (HTTP %d: %s).\n", pingCode, pingBody.c_str());
    }
  }

  return false;
}

bool enviarHeartbeatDispositivo() {
  if (WiFi.status() != WL_CONNECTED || strlen(DEVICE_CODE) == 0) {
    return true;
  }

  HTTPClient http;
  String url = String(SERVER_URL) + ENDPOINT_HEARTBEAT;
  if (!iniciarHttp(http, url)) {
    return false;
  }

  http.addHeader("Content-Type", "application/json");
  agregarHeadersAuth(http);

  JsonDocument doc;
  doc["codigoDispositivo"] = DEVICE_CODE;

  String body;
  serializeJson(doc, body);

  int httpCode = http.POST(body);
  String resp = httpCode > 0 ? http.getString() : http.errorToString(httpCode);
  http.end();

  if (httpCode == 200) {
    Serial.printf("[HEARTBEAT] OK (%s): %s\n", DEVICE_CODE, resp.c_str());
    return true;
  }
  if (httpCode == 404) {
    Serial.printf("[HEARTBEAT] AVISO (HTTP 404): '%s' no existe o está inactivo en public.dispositivos_iot.\n",
                  DEVICE_CODE);
    return true;  // El servidor sigue operativo aunque el lector no esté dado de alta aún
  }
  if (httpCode == 401 || httpCode == 403) {
    Serial.printf("[HEARTBEAT] ERROR AUTH (HTTP %d): %s\n", httpCode, resp.c_str());
    return false;
  }

  Serial.printf("[HEARTBEAT] Error HTTP %d: %s\n", httpCode, resp.c_str());
  return false;
}

bool sincronizarEstadoServidor() {
  if (!verificarSaludServidor()) {
    return false;
  }
  if (strlen(DEVICE_CODE) > 0) {
    return enviarHeartbeatDispositivo();
  }
  return true;
}

// =============================================================
//                PARSEO DE PAYLOAD QR
// =============================================================
bool esUuidValido(const String& s) {
  if (s.length() != 36) {
    return false;
  }
  for (int i = 0; i < 36; i++) {
    char c = s.charAt(i);
    if (i == 8 || i == 13 || i == 18 || i == 23) {
      if (c != '-') return false;
    } else if (!isxdigit(static_cast<unsigned char>(c))) {
      return false;
    }
  }
  return true;
}

QrPayload parsearCargaQr(const String& raw) {
  QrPayload out;
  out.codigoQr = "";
  out.alumnoId = "";
  out.tieneSegundaPasada = false;
  out.segundaPasada = false;

  String clean = raw;
  clean.trim();
  if (clean.length() == 0) {
    return out;
  }

  // Formato JSON opcional: {"codigoQr":"CLS_...","alumnoId":"<uuid>","segundaPasada":true}
  if (clean.startsWith("{") && clean.endsWith("}")) {
    JsonDocument qrDoc;
    DeserializationError err = deserializeJson(qrDoc, clean);
    if (!err && qrDoc.is<JsonObject>()) {
      const char* codigo = qrDoc["codigoQr"] | (qrDoc["codigo"] | "");
      if (strlen(codigo) > 0) {
        out.codigoQr = String(codigo);
        out.codigoQr.trim();

        const char* aid = qrDoc["alumnoId"] | "";
        String aidStr(aid);
        aidStr.trim();
        if (esUuidValido(aidStr)) {
          out.alumnoId = aidStr;
        }

        if (!qrDoc["segundaPasada"].isNull()) {
          out.tieneSegundaPasada = true;
          out.segundaPasada = qrDoc["segundaPasada"] | false;
        }
        return out;
      }
    }
  }

  // Formato pipe opcional: TOKEN|<uuid>[|2]
  int p1 = clean.indexOf('|');
  if (p1 > 0) {
    String token = clean.substring(0, p1);
    token.trim();
    int p2 = clean.indexOf('|', p1 + 1);
    String parteAlumno = p2 > 0 ? clean.substring(p1 + 1, p2) : clean.substring(p1 + 1);
    parteAlumno.trim();

    if (token.length() > 0 && esUuidValido(parteAlumno)) {
      out.codigoQr = token;
      out.alumnoId = parteAlumno;
      if (p2 > 0) {
        String flag = clean.substring(p2 + 1);
        flag.trim();
        flag.toLowerCase();
        if (flag == "2" || flag == "true" || flag == "segunda") {
          out.tieneSegundaPasada = true;
          out.segundaPasada = true;
        }
      }
      return out;
    }
  }

  // Formato estándar: token plano (USR_..., VIS_..., CLS_...)
  if (clean.length() > MAX_QR_LEN) {
    clean = clean.substring(0, MAX_QR_LEN);
  }
  out.codigoQr = clean;
  return out;
}

// =============================================================
//           VALIDACIÓN Y CLASES EN iot-api
// =============================================================
bool verificarRedAntesDeEnvio() {
  if (WiFi.status() != WL_CONNECTED) {
    mostrarLcd("SIN WIFI", "RECONECTANDO...");
    return false;
  }
  if (!servidorOnline) {
    Serial.println("[SERVIDOR] Estaba offline, reintentando /health antes de enviar...");
    mostrarLcd("VERIFICANDO RED", "ESPERE POR FAVOR");
    servidorOnline = verificarSaludServidor();
    digitalWrite(LED_ESTADO, servidorOnline ? HIGH : LOW);
    if (!servidorOnline) {
      contadorErrores++;
      indicarErrorConMensaje("SIN CONEXION", "REINTENTANDO...");
      return false;
    }
  }
  return true;
}

bool ejecutarPostJson(
    const char* endpoint,
    JsonDocument& doc,
    int& httpCodeOut,
    JsonDocument& respDocOut,
    EstadoValidacion& errEstadoOut,
    String& msgOut) {
  httpCodeOut = 0;
  errEstadoOut = RESULTADO_ERROR_SERVIDOR;
  msgOut = "Sin respuesta";

  if (WiFi.status() != WL_CONNECTED) {
    msgOut = "Sin conexión WiFi";
    return false;
  }

  HTTPClient http;
  String url = String(SERVER_URL) + endpoint;
  if (!iniciarHttp(http, url)) {
    msgOut = "No se pudo abrir conexión HTTP";
    return false;
  }

  http.addHeader("Content-Type", "application/json");
  agregarHeadersAuth(http);

  String jsonBody;
  serializeJson(doc, jsonBody);
  Serial.printf("[HTTP] POST %s\n", url.c_str());
  Serial.printf("[HTTP] Body: %s\n", jsonBody.c_str());

  httpCodeOut = http.POST(jsonBody);
  if (httpCodeOut <= 0) {
    msgOut = http.errorToString(httpCodeOut);
    Serial.printf("[HTTP] Error de red (%d): %s\n", httpCodeOut, msgOut.c_str());
    http.end();
    return false;
  }

  String respuesta = http.getString();
  http.end();
  Serial.printf("[HTTP] Respuesta (%d): %s\n", httpCodeOut, respuesta.c_str());

  DeserializationError err = deserializeJson(respDocOut, respuesta);
  if (!err && respDocOut.is<JsonObject>()) {
    msgOut = String(respDocOut["message"] | "Sin mensaje");
  }

  if (httpCodeOut == 404) {
    errEstadoOut = RESULTADO_ENDPOINT_NO_DEPLOY;
    return false;
  }
  if (httpCodeOut == 401 || httpCodeOut == 403) {
    errEstadoOut = RESULTADO_ERROR_AUTH;
    return false;
  }
  if (httpCodeOut == 429) {
    errEstadoOut = RESULTADO_RATE_LIMIT;
    return false;
  }

  return true;
}

bool manejarFalloComunHttp(EstadoValidacion est, int httpCode) {
  contadorErrores++;
  if (est == RESULTADO_ERROR_AUTH) {
    Serial.println("[AUTH] CRITICO: Revisa API_KEY o DEVICE_CODE / X-Device-Code.");
    indicarErrorConMensaje("ERROR DE AUTH", "REVISAR API KEY");
    return true;
  }
  if (est == RESULTADO_RATE_LIMIT) {
    Serial.println("[RATE_LIMIT] Límite de 120 req/min alcanzado en iot-api.");
    indicarErrorConMensaje("LIMITE EXCEDIDO", "ESPERE 1 MINUTO");
    return true;
  }
  if (est == RESULTADO_ENDPOINT_NO_DEPLOY) {
    Serial.println("[IOT-API] Endpoint de teclado devolvió 404; falta redesplegar backend/iot-api.");
    indicarErrorConMensaje("ACTUALIZAR API", "ENDPOINT 404");
    return true;
  }

  if (httpCode < 0 || httpCode >= 500) {
    servidorOnline = false;
    digitalWrite(LED_ESTADO, LOW);
  }
  indicarErrorConMensaje("SIN CONEXION", "REINTENTANDO...");
  return true;
}

ValidacionResultado validarQrEnServidor(const QrPayload& payload) {
  ValidacionResultado res;
  res.estado = RESULTADO_ERROR_SERVIDOR;
  res.httpCode = 0;
  res.mensaje = "Sin respuesta";
  res.tipo = "";
  res.categoria = "";
  res.motivo = "";
  res.alumnoNombre = "";
  res.estadoAsistencia = "";
  res.accion = "";
  res.claseId = "";
  res.reservacionId = "";
  res.materia = "";
  res.grupo = "";
  res.salon = "";
  res.profesor = "";
  res.duracionMin = 90;

  JsonDocument doc;
  doc["codigoQr"] = payload.codigoQr;
  if (strlen(ZONE_ID) > 0) {
    doc["zoneId"] = ZONE_ID;
  }
  if (strlen(DEVICE_CODE) > 0) {
    doc["dispositivoCodigo"] = DEVICE_CODE;
  }
  if (payload.alumnoId.length() > 0 && esUuidValido(payload.alumnoId)) {
    doc["alumnoId"] = payload.alumnoId;
  }
  bool segundaPasada = payload.tieneSegundaPasada
      ? payload.segundaPasada
      : (claseActiva ? claseActivaSegundaPasada : SEGUNDA_PASADA_DEFAULT);
  if (segundaPasada) {
    doc["segundaPasada"] = true;
  }
  if (claseActiva && claseActivaId.length() > 0 && esUuidValido(claseActivaId)) {
    doc["claseId"] = claseActivaId;
    if (claseActivaReservacionId.length() > 0 && esUuidValido(claseActivaReservacionId)) {
      doc["reservacionId"] = claseActivaReservacionId;
    }
  } else if (enVentanaClaseFinalizada() && esUuidValido(claseFinalizadaId)) {
    // Clase recien finalizada: el servidor responde "La clase ya termino" (los codigos del profesor
    // se siguen procesando como inicio de clase antes de revisar la asistencia)
    doc["claseId"] = claseFinalizadaId;
  }

  JsonDocument respDoc;
  EstadoValidacion errEst = RESULTADO_ERROR_SERVIDOR;
  if (!ejecutarPostJson(ENDPOINT_VALIDAR, doc, res.httpCode, respDoc, errEst, res.mensaje)) {
    res.estado = errEst;
    return res;
  }

  res.tipo             = String(respDoc["tipo"] | "");
  res.categoria        = String(respDoc["categoria"] | "");
  res.motivo           = String(respDoc["motivo"] | "");
  res.alumnoNombre     = String(respDoc["alumno"] | "");
  res.estadoAsistencia = String(respDoc["estadoAsistencia"] | "");
  res.accion           = String(respDoc["accion"] | "");
  res.claseId          = String(respDoc["claseId"] | "");
  res.reservacionId    = String(respDoc["reservacionId"] | "");
  res.materia          = String(respDoc["materia"] | "CLASE");
  res.grupo            = String(respDoc["grupo"] | "");
  res.salon            = String(respDoc["salon"] | "");
  res.profesor         = String(respDoc["profesor"] | "");
  res.duracionMin      = respDoc["duracionMin"] | 90;

  if (res.httpCode == 200 && (respDoc["success"] | false)) {
    res.estado = RESULTADO_CONCEDIDO;
    return res;
  }

  if (res.httpCode == 400) {
    res.estado = (res.motivo == "rebote_lector") ? RESULTADO_REBOTE : RESULTADO_DENEGADO;
    return res;
  }

  res.estado = RESULTADO_ERROR_SERVIDOR;
  return res;
}

ClaseInicioResultado iniciarClaseEnServidor(const String& numeroEmpleado, const String& codigoQr) {
  ClaseInicioResultado res;
  res.estado = RESULTADO_ERROR_SERVIDOR;
  res.httpCode = 0;
  res.mensaje = "Sin respuesta";
  res.motivo = "";
  res.accion = "";
  res.claseId = "";
  res.reservacionId = "";
  res.materia = "";
  res.grupo = "";
  res.salon = "";
  res.profesor = "";
  res.duracionMin = 90;

  JsonDocument doc;
  if (numeroEmpleado.length() > 0) doc["numeroEmpleado"] = numeroEmpleado;
  if (codigoQr.length() > 0)       doc["codigoQr"] = codigoQr;
  if (strlen(ZONE_ID) > 0)         doc["zoneId"] = ZONE_ID;
  if (strlen(DEVICE_CODE) > 0)     doc["dispositivoCodigo"] = DEVICE_CODE;

  JsonDocument respDoc;
  EstadoValidacion errEst = RESULTADO_ERROR_SERVIDOR;
  if (!ejecutarPostJson(ENDPOINT_INICIAR_CLASE, doc, res.httpCode, respDoc, errEst, res.mensaje)) {
    res.estado = errEst;
    return res;
  }

  res.motivo = String(respDoc["motivo"] | "");
  if (res.httpCode == 200 && (respDoc["success"] | false)) {
    res.estado        = RESULTADO_CONCEDIDO;
    res.accion        = String(respDoc["accion"] | "");
    res.claseId       = String(respDoc["claseId"] | "");
    res.reservacionId = String(respDoc["reservacionId"] | "");
    res.materia       = String(respDoc["materia"] | "CLASE");
    res.grupo         = String(respDoc["grupo"] | "");
    res.salon         = String(respDoc["salon"] | "");
    res.profesor      = String(respDoc["profesor"] | "");
    res.duracionMin   = respDoc["duracionMin"] | 90;
    return res;
  }

  if (res.httpCode == 400) {
    res.estado = RESULTADO_DENEGADO;
    return res;
  }

  res.estado = RESULTADO_ERROR_SERVIDOR;
  return res;
}

ValidacionResultado cerrarClaseEnServidor(const String& claseId, const String& numeroEmpleado, const String& codigoQr) {
  ValidacionResultado res;
  res.estado = RESULTADO_ERROR_SERVIDOR;
  res.httpCode = 0;
  res.mensaje = "Sin respuesta";
  res.tipo = "salida";
  res.categoria = "asistencia_clase";
  res.motivo = "";

  JsonDocument doc;
  doc["claseId"] = claseId;
  if (numeroEmpleado.length() > 0) doc["numeroEmpleado"] = numeroEmpleado;
  if (codigoQr.length() > 0)       doc["codigoQr"] = codigoQr;
  if (strlen(ZONE_ID) > 0)         doc["zoneId"] = ZONE_ID;
  if (strlen(DEVICE_CODE) > 0)     doc["dispositivoCodigo"] = DEVICE_CODE;

  JsonDocument respDoc;
  EstadoValidacion errEst = RESULTADO_ERROR_SERVIDOR;
  if (!ejecutarPostJson(ENDPOINT_CERRAR_CLASE, doc, res.httpCode, respDoc, errEst, res.mensaje)) {
    res.estado = errEst;
    return res;
  }

  res.motivo = String(respDoc["motivo"] | "");
  if (res.httpCode == 200 && (respDoc["success"] | false)) {
    res.estado = RESULTADO_CONCEDIDO;
    return res;
  }

  if (res.httpCode == 400) {
    res.estado = RESULTADO_DENEGADO;
    return res;
  }

  res.estado = RESULTADO_ERROR_SERVIDOR;
  return res;
}

ValidacionResultado registrarAsistenciaMatriculaEnServidor(const String& matricula) {
  ValidacionResultado res;
  res.estado = RESULTADO_ERROR_SERVIDOR;
  res.httpCode = 0;
  res.mensaje = "Sin respuesta";
  res.tipo = "entrada";
  res.categoria = "asistencia_clase";
  res.motivo = "";
  res.alumnoNombre = "";
  res.estadoAsistencia = "";
  res.accion = "";
  res.claseId = "";
  res.reservacionId = "";
  res.materia = "";
  res.grupo = "";
  res.salon = "";
  res.profesor = "";
  res.duracionMin = 90;

  JsonDocument doc;
  doc["matricula"] = matricula;
  doc["claseId"]   = claseActivaId;
  if (claseActivaReservacionId.length() > 0 && esUuidValido(claseActivaReservacionId)) {
    doc["reservacionId"] = claseActivaReservacionId;
  }
  if (strlen(ZONE_ID) > 0)     doc["zoneId"] = ZONE_ID;
  if (strlen(DEVICE_CODE) > 0) doc["dispositivoCodigo"] = DEVICE_CODE;
  if (claseActivaSegundaPasada) {
    doc["segundaPasada"] = true;
  }

  JsonDocument respDoc;
  EstadoValidacion errEst = RESULTADO_ERROR_SERVIDOR;
  if (!ejecutarPostJson(ENDPOINT_ASISTENCIA_MAT, doc, res.httpCode, respDoc, errEst, res.mensaje)) {
    res.estado = errEst;
    return res;
  }

  res.motivo           = String(respDoc["motivo"] | "");
  res.alumnoNombre     = String(respDoc["alumno"] | "");
  res.estadoAsistencia = String(respDoc["estadoAsistencia"] | "");
  res.tipo             = String(respDoc["tipo"] | "entrada");
  // Si el valor tecleado era un PIN de profesor, el servidor responde como inicio_clase
  if (String(respDoc["categoria"] | "") == "inicio_clase") {
    res.categoria     = "inicio_clase";
    res.accion        = String(respDoc["accion"] | "");
    res.claseId       = String(respDoc["claseId"] | "");
    res.reservacionId = String(respDoc["reservacionId"] | "");
    res.materia       = String(respDoc["materia"] | "CLASE");
    res.grupo         = String(respDoc["grupo"] | "");
    res.salon         = String(respDoc["salon"] | "");
    res.profesor      = String(respDoc["profesor"] | "");
    res.duracionMin   = respDoc["duracionMin"] | 90;
  }

  if (res.httpCode == 200 && (respDoc["success"] | false)) {
    res.estado = RESULTADO_CONCEDIDO;
    return res;
  }

  if (res.httpCode == 400) {
    res.estado = (res.motivo == "rebote_lector" && res.categoria != "inicio_clase") ? RESULTADO_REBOTE : RESULTADO_DENEGADO;
    return res;
  }

  res.estado = RESULTADO_ERROR_SERVIDOR;
  return res;
}

// Una respuesta de /accesos/validar corresponde a un inicio de clase cuando el
// servidor reconocio el QR dinamico del profesor.
bool esRespuestaInicioClase(const ValidacionResultado& res) {
  return res.categoria == "inicio_clase" ||
         res.accion == "clase_iniciada" ||
         res.accion == "clase_en_curso" ||
         res.accion == "clase_cerrada";
}

// Activa la ventana de clase en el lector (compartido por teclado y escaneo).
void activarClase(const String& claseId, const String& reservacionId, const String& materia,
                  const String& grupo, const String& profesor, int duracionMin, bool enCurso) {
  claseActiva              = true;
  claseActivaId            = claseId;
  claseActivaReservacionId = reservacionId;
  claseActivaMateria       = materia;
  claseActivaGrupo         = grupo;
  claseActivaSegundaPasada = false;
  int mins = constrain(duracionMin, 1, 240);
  claseActivaExpiraMs      = millis() + (unsigned long)mins * 60000UL;

  Serial.printf("[CLASE] INICIADA: %s (%s) | Prof=%s | ID=%s | Expira en %d min\n",
                claseActivaMateria.c_str(), claseActivaGrupo.c_str(),
                profesor.c_str(), claseActivaId.c_str(), mins);

  unsigned long inicioMs = millis();
  digitalWrite(BUZZER_PIN, LOW);
  setIndicadoresVerdeRojo(true, false);
  mostrarLcd(enCurso ? "\x01 CLASE EN CURSO" : "\x01 CLASE INICIADA", claseActivaMateria);
  beep(250, 1);
  indicadorActivo = true;
  indicadorApagarEnMs = inicioMs + FOCO_VERDE_MS;
}

// Limpia el estado local de la clase y devuelve el teclado a reposo.
void limpiarClaseActiva() {
  if (claseActiva && claseActivaId.length() > 0) {
    // Recuerda la clase que acaba de terminar para rechazar con claridad a quien intente entrar despues
    claseFinalizadaId      = claseActivaId;
    claseFinalizadaHastaMs = millis() + CLASE_FINALIZADA_MS;
  }
  claseActiva              = false;
  claseActivaId            = "";
  claseActivaReservacionId = "";
  claseActivaMateria       = "";
  claseActivaGrupo         = "";
  claseActivaSegundaPasada = false;
  if (estadoTeclado == TECLADO_INGRESO_ALUMNO || estadoTeclado == TECLADO_CERRAR_CLASE ||
      estadoTeclado == TECLADO_INGRESO_PROFE) {
    estadoTeclado = TECLADO_REPOSO;
    bufferTeclado = "";
  }
}

bool enVentanaClaseFinalizada() {
  return !claseActiva && claseFinalizadaId.length() > 0 &&
         (long)(claseFinalizadaHastaMs - millis()) > 0;
}

void indicarClaseFinalizadaDenegada() {
  Serial.println("[ACCESO] DENEGADO | la clase ya finalizo");
  unsigned long inicioMs = millis();
  digitalWrite(BUZZER_PIN, LOW);
  setIndicadoresVerdeRojo(false, true);
  mostrarLcd("\x02 ACCESO DENEG.", "CLASE FINALIZADA");
  beep(150, 3);
  indicadorActivo = true;
  indicadorApagarEnMs = inicioMs + FOCO_ROJO_MS;
}

void mostrarClaseCerrada() {
  unsigned long inicioMs = millis();
  digitalWrite(BUZZER_PIN, LOW);
  setIndicadoresVerdeRojo(true, false);
  mostrarLcd("\x01 CLASE CERRADA", "PASE FINALIZADO");
  beep(150, 2);
  indicadorActivo = true;
  indicadorApagarEnMs = inicioMs + FOCO_VERDE_MS;
}

// Aplica la accion que decidio el servidor para el codigo del profesor (toggle).
void aplicarAccionProfesor(const String& accion, const String& claseId, const String& reservacionId,
                           const String& materia, const String& grupo, const String& profesor, int duracionMin) {
  if (accion == "clase_cerrada") {
    Serial.printf("[CLASE] CERRADA por el servidor (%s).\n", claseActivaMateria.c_str());
    limpiarClaseActiva();
    mostrarClaseCerrada();
    return;
  }
  if (!esUuidValido(claseId)) {
    Serial.println("[CLASE] Respuesta de inicio sin claseId valido, ignorada.");
    mostrarLcd("\x02 ERROR CLASE", "SIN ID DE CLASE");
    return;
  }
  activarClase(claseId, reservacionId, materia, grupo, profesor, duracionMin,
               accion == "clase_en_curso");
}

// Rechazo de inicio de clase (teclado o escaneo): mismos textos en ambos flujos.
void mostrarRechazoInicioClase(const String& motivo) {
  contadorDenegados++;
  digitalWrite(BUZZER_PIN, LOW);
  setIndicadoresVerdeRojo(false, true);
  if (motivo == "zona_no_autorizada") {
    mostrarLcd("\x02 ACCESO DENEG.", "SOLO PROFESORES");
  } else if (motivo == "no_encontrado") {
    mostrarLcd("\x02 NO ENCONTRADO", "CODIGO INVALIDO");
  } else if (motivo == "usuario_inactivo") {
    mostrarLcd("\x02 ACCESO DENEG.", "CUENTA INACTIVA");
  } else if (motivo == "sin_reserva_activa") {
    mostrarLcd("\x02 NO INICIADA", "SIN CLASE ASIG.");
  } else if (motivo == "expirado") {
    mostrarLcd("\x02 NO INICIADA", "CODIGO EXPIRADO");
  } else if (motivo == "sin_usos_disponibles") {
    mostrarLcd("\x02 NO INICIADA", "CODIGO YA USADO");
  } else {
    mostrarLcd("\x02 NO INICIADA", motivo);
  }
  beep(150, 3);
  indicadorActivo = true;
  indicadorApagarEnMs = millis() + FOCO_ROJO_MS;
}

void ejecutarInicioClase(const String& numeroEmpleado, const String& codigoQr) {
  if (!verificarRedAntesDeEnvio()) return;

  mostrarLcd("VALIDANDO PROF.", "ESPERE POR FAVOR");
  ClaseInicioResultado res = iniciarClaseEnServidor(numeroEmpleado, codigoQr);

  if (res.estado == RESULTADO_CONCEDIDO) {
    aplicarAccionProfesor(res.accion, res.claseId, res.reservacionId, res.materia, res.grupo,
                          res.profesor, res.duracionMin);
    return;
  }

  if (res.estado == RESULTADO_DENEGADO) {
    mostrarRechazoInicioClase(res.motivo);
    return;
  }

  manejarFalloComunHttp(res.estado, res.httpCode);
}

void ejecutarCierreClase(const String& numeroEmpleado, const String& codigoQr) {
  if (!claseActiva) {
    indicarAvisoTemporal("SIN CLASE ACTIVA", "PROFE PULSE [A]", true);
    return;
  }
  if (!verificarRedAntesDeEnvio()) return;

  mostrarLcd("CERRANDO CLASE..", "ESPERE POR FAVOR");
  ValidacionResultado res = cerrarClaseEnServidor(claseActivaId, numeroEmpleado, codigoQr);

  if (res.estado == RESULTADO_CONCEDIDO) {
    Serial.printf("[CLASE] CERRADA correctamente (%s).\n", claseActivaMateria.c_str());
    limpiarClaseActiva();
    mostrarClaseCerrada();
    return;
  }

  if (res.estado == RESULTADO_DENEGADO) {
    contadorDenegados++;
    digitalWrite(BUZZER_PIN, LOW);
    setIndicadoresVerdeRojo(false, true);
    if (res.motivo == "zona_no_autorizada") {
      mostrarLcd("\x02 NO AUTORIZADO", "FALTA TITULAR");
    } else if (res.motivo == "no_encontrado") {
      mostrarLcd("\x02 NO ENCONTRADO", "CODIGO INVALIDO");
    } else {
      mostrarLcd("\x02 ERROR CIERRE", "INTENTE DE NUEVO");
    }
    beep(150, 3);
    indicadorActivo = true;
    indicadorApagarEnMs = millis() + FOCO_ROJO_MS;
    return;
  }

  manejarFalloComunHttp(res.estado, res.httpCode);
}

void ejecutarAsistenciaMatricula(const String& matricula) {
  if (!claseActiva || claseActivaId.length() == 0) {
    indicarAvisoTemporal("SIN CLASE ACTIVA", "PROFE PULSE [A]", true);
    return;
  }
  if (!verificarRedAntesDeEnvio()) return;

  contadorEscaneos++;
  Serial.printf("\n[MATRICULA] Enviando '%s' a clase=%s (%s)\n",
                matricula.c_str(), claseActivaMateria.c_str(),
                claseActivaSegundaPasada ? "2da pasada" : "1ra pasada");

  // 6 digitos puede ser el codigo del profesor: el servidor decide, no se asume alumno
  bool posibleCodigoProfe = (matricula.length() == 6);
  mostrarLcd(posibleCodigoProfe ? "VALIDANDO..." : "VALIDANDO ALUMNO", "ESPERE POR FAVOR");
  ValidacionResultado res = registrarAsistenciaMatriculaEnServidor(matricula);

  if (res.categoria == "inicio_clase") {
    // Accion de profesor (iniciar/cerrar/otra clase): nunca es asistencia de alumno
    if (res.estado == RESULTADO_CONCEDIDO) {
      contadorAccesos++;
      aplicarAccionProfesor(res.accion, res.claseId, res.reservacionId, res.materia, res.grupo,
                            res.profesor, res.duracionMin);
    } else if (res.estado == RESULTADO_DENEGADO || res.estado == RESULTADO_REBOTE) {
      mostrarRechazoInicioClase(res.motivo);
    } else {
      manejarFalloComunHttp(res.estado, res.httpCode);
    }
    return;
  }

  switch (res.estado) {
    case RESULTADO_CONCEDIDO:
      contadorAccesos++;
      indicarAccesoConcedido(res.tipo, res.categoria, res.alumnoNombre, res.estadoAsistencia);
      break;

    case RESULTADO_REBOTE:
      contadorRebotes++;
      if (esEsperaSalida(res.mensaje)) {
        indicarReboteLector("TERMINADO", "LA CLASE NO HA");
      } else {
        indicarReboteLector("PASE REPETIDO");
      }
      break;

    case RESULTADO_DENEGADO:
      contadorDenegados++;
      indicarAccesoDenegado(res.motivo, "asistencia_clase");
      break;

    default:
      manejarFalloComunHttp(res.estado, res.httpCode);
      break;
  }
}

void verificarExpiracionClase() {
  if (claseActiva && (long)(millis() - claseActivaExpiraMs) >= 0) {
    Serial.printf("[CLASE] Ventana expirada automáticamente (%s).\n", claseActivaMateria.c_str());
    limpiarClaseActiva();
    indicarAvisoTemporal("CLASE", "FINALIZADA", false);
  }
}

void inicializarTeclado() {
#if KEYPAD_ENABLED
  teclado4x4.setDebounceTime(35);
  Serial.printf("Teclado 4x4:   Filas={%d,%d,%d,%d} | Cols={%d,%d,%d,%d}\n",
                keypadPinesFilas[0], keypadPinesFilas[1], keypadPinesFilas[2], keypadPinesFilas[3],
                keypadPinesCols[0], keypadPinesCols[1], keypadPinesCols[2], keypadPinesCols[3]);
#else
  Serial.println("Teclado 4x4:   Deshabilitado (KEYPAD_ENABLED=false)");
#endif
}

String formatearBufferLcd(const String& buf) {
  if (buf.length() == 0) {
    return "> ";
  }
  if (buf.length() <= LCD_COLS - 2) {
    return "> " + buf;
  }
  return ">" + buf.substring(buf.length() - (LCD_COLS - 1));
}

void procesarTeclado() {
#if KEYPAD_ENABLED
  if (estadoTeclado != TECLADO_REPOSO && (millis() - ultimaTeclaMs >= KEYPAD_TIMEOUT_MS)) {
    Serial.println("[TECLADO] Tiempo agotado en captura, volviendo a reposo.");
    estadoTeclado = TECLADO_REPOSO;
    bufferTeclado = "";
    if (!indicadorActivo) {
      mostrarLcdEstadoReposo();
    }
  }

  char tecla = teclado4x4.getKey();
  if (!tecla) {
    return;
  }

  ultimaTeclaMs = millis();

  // Permite que el siguiente alumno o profesor escriba sin esperar que termine el aviso anterior
  if (indicadorActivo) {
    indicadorActivo = false;
    digitalWrite(BUZZER_PIN, LOW);
    setIndicadoresVerdeRojo(false, MODO_SEMAFORO_REPOSO);
  }

  if (estadoTeclado == TECLADO_REPOSO) {
    if (tecla == 'A') {
      estadoTeclado = TECLADO_INGRESO_PROFE;
      bufferTeclado = "";
      beep(35, 1);
      mostrarLcdEstadoReposo();
      return;
    }

    if (tecla == 'B') {
      if (!claseActiva) {
        indicarAvisoTemporal("SIN CLASE ACTIVA", "PROFE PULSE [A]", true);
      } else {
        claseActivaSegundaPasada = !claseActivaSegundaPasada;
        Serial.printf("[CLASE] Modo cambiado a %s.\n",
                      claseActivaSegundaPasada ? "2DA PASADA" : "1RA PASADA");
        indicarAvisoTemporal(
            claseActivaSegundaPasada ? "MODO 2DA PASADA" : "MODO 1RA PASADA",
            claseActivaMateria,
            false);
      }
      return;
    }

    if (tecla == 'D') {
      if (!claseActiva) {
        indicarAvisoTemporal("SIN CLASE ACTIVA", "PROFE PULSE [A]", true);
      } else {
        estadoTeclado = TECLADO_CERRAR_CLASE;
        bufferTeclado = "";
        beep(35, 1);
        mostrarLcdEstadoReposo();
      }
      return;
    }

    if (tecla >= '0' && tecla <= '9') {
      if (!claseActiva && enVentanaClaseFinalizada()) {
        // La clase ya termino: cualquier intento de entrar se rechaza
        indicarClaseFinalizadaDenegada();
      } else if (!claseActiva) {
        // Bloqueo estricto: sin clase activa no se admite acceso por teclado
        indicarAvisoTemporal("SIN CLASE ACTIVA", "PROFE PULSE [A]", true);
      } else {
        estadoTeclado = TECLADO_INGRESO_ALUMNO;
        bufferTeclado = String(tecla);
        beep(20, 1);
        mostrarLcdEstadoReposo();
      }
      return;
    }

    beep(20, 1);
    mostrarLcdEstadoReposo();
    return;
  }

  // Estados de captura: TECLADO_INGRESO_PROFE, TECLADO_INGRESO_ALUMNO, TECLADO_CERRAR_CLASE
  if (tecla == 'C') {
    estadoTeclado = TECLADO_REPOSO;
    bufferTeclado = "";
    beep(25, 1);
    mostrarLcdEstadoReposo();
    return;
  }

  if (tecla == '*') {
    if (bufferTeclado.length() > 0) {
      bufferTeclado.remove(bufferTeclado.length() - 1);
    }
    if (estadoTeclado == TECLADO_INGRESO_ALUMNO && bufferTeclado.length() == 0) {
      estadoTeclado = TECLADO_REPOSO;
    }
    beep(20, 1);
    mostrarLcdEstadoReposo();
    return;
  }

  if (tecla >= '0' && tecla <= '9') {
    if (bufferTeclado.length() < MAX_INPUT_TECLADO) {
      bufferTeclado += tecla;
      beep(20, 1);
    } else {
      beep(70, 2);
    }
    mostrarLcdEstadoReposo();
    return;
  }

  if (tecla == '#') {
    if (bufferTeclado.length() == 0) {
      beep(70, 2);
      mostrarLcdEstadoReposo();
      return;
    }

    String codigoCapturado = bufferTeclado;
    EstadoTeclado accion = estadoTeclado;
    bufferTeclado = "";
    estadoTeclado = TECLADO_REPOSO;

    if (accion == TECLADO_INGRESO_PROFE) {
      ejecutarInicioClase(codigoCapturado, "");
    } else if (accion == TECLADO_CERRAR_CLASE) {
      ejecutarCierreClase(codigoCapturado, "");
    } else if (accion == TECLADO_INGRESO_ALUMNO) {
      ejecutarAsistenciaMatricula(codigoCapturado);
    }
    return;
  }

  // Ignorar otras letras (A/B/D) durante captura para evitar salidas accidentales
  beep(60, 2);
#endif
}

// =============================================================
//                LECTURA QR DEL GM65 (UART)
// =============================================================
String leerQrGM65() {
  while (Serial2.available()) {
    uint8_t rawByte = static_cast<uint8_t>(Serial2.read());
    bytesRecibidosGM65++;
    ultimoByteGM65Ms = millis();

    if (rawByte == '\n' || rawByte == '\r') {
      if (bufferSerial.length() > 0) {
        String resultado = bufferSerial;
        resultado.trim();
        bufferSerial = "";
        return resultado;
      }
      continue;
    }

    // Conservar solo ASCII imprimible (descarta tramas binarias ACK / control del GM65)
    if (rawByte >= 0x20 && rawByte <= 0x7E) {
      if (bufferSerial.length() < MAX_QR_LEN) {
        bufferSerial += static_cast<char>(rawByte);
      } else {
        Serial.println("[GM65] QR excede MAX_QR_LEN (256), truncando exceso...");
      }
    }
  }

  // Fallback por si el GM65 no tiene configurado sufijo CR/LF
  if (bufferSerial.length() > 0 && (millis() - ultimoByteGM65Ms > GM65_IDLE_FLUSH_MS)) {
    String resultado = bufferSerial;
    resultado.trim();
    bufferSerial = "";
    return resultado;
  }

  return "";
}

void limpiarBufferGM65() {
  while (Serial2.available()) {
    Serial2.read();
  }
  bufferSerial = "";
}

// =============================================================
//              PANTALLA LCD 16x2 I2C (HW-61)
// =============================================================
uint8_t detectarDireccionLcdI2c() {
#if LCD_ENABLED
  if (LCD_I2C_ADDR_OVERRIDE != 0x00) {
    Wire.beginTransmission(LCD_I2C_ADDR_OVERRIDE);
    if (Wire.endTransmission() == 0) {
      return LCD_I2C_ADDR_OVERRIDE;
    }
    return 0x00;
  }

  const uint8_t candidatas[] = {0x27, 0x3F};
  for (uint8_t i = 0; i < sizeof(candidatas); i++) {
    Wire.beginTransmission(candidatas[i]);
    if (Wire.endTransmission() == 0) {
      return candidatas[i];
    }
  }

  for (uint8_t addr = 0x20; addr <= 0x3F; addr++) {
    Wire.beginTransmission(addr);
    if (Wire.endTransmission() == 0) {
      return addr;
    }
  }
#endif
  return 0x00;
}

void inicializarLcd() {
#if LCD_ENABLED
  Wire.begin(LCD_SDA_PIN, LCD_SCL_PIN);
  lcdDireccionI2c = detectarDireccionLcdI2c();

  if (lcdDireccionI2c == 0x00) {
    lcdDisponible = false;
    Serial.println("[LCD] No se detectó pantalla I2C (SDA=D21, SCL=D22); operando solo con indicadores.");
    return;
  }

  if (lcd == nullptr) {
    lcd = new LiquidCrystal_I2C(lcdDireccionI2c, LCD_COLS, LCD_ROWS);
  }
  lcd->init();
  lcd->backlight();

  // Caracteres personalizados en slots 1 y 2 (nunca usar slot 0 en Arduino String)
  uint8_t charCheck[8] = {0x00, 0x01, 0x03, 0x16, 0x1C, 0x08, 0x00, 0x00};
  uint8_t charCross[8] = {0x00, 0x1B, 0x0E, 0x04, 0x0E, 0x1B, 0x00, 0x00};
  lcd->createChar(1, charCheck);
  lcd->createChar(2, charCross);

  lcdDisponible = true;
  lcdUltimaLinea1 = "";
  lcdUltimaLinea2 = "";
  Serial.printf("Pantalla LCD:  I2C 0x%02X | SDA=D%d, SCL=D%d (%dx%d)\n",
                lcdDireccionI2c, LCD_SDA_PIN, LCD_SCL_PIN, LCD_COLS, LCD_ROWS);
  mostrarLcd("CONTROL+ IOT", "INICIANDO...");
#else
  lcdDisponible = false;
#endif
}

String sanitizarTextoLcd(const String& texto) {
  String s = texto;
  s.replace("á", "a"); s.replace("Á", "A");
  s.replace("é", "e"); s.replace("É", "E");
  s.replace("í", "i"); s.replace("Í", "I");
  s.replace("ó", "o"); s.replace("Ó", "O");
  s.replace("ú", "u"); s.replace("Ú", "U");
  s.replace("ü", "u"); s.replace("Ü", "U");
  s.replace("ñ", "n"); s.replace("Ñ", "N");
  s.replace("¡", "");  s.replace("¿", "");

  String out = "";
  out.reserve(s.length());
  for (unsigned int i = 0; i < s.length(); i++) {
    uint8_t b = static_cast<uint8_t>(s.charAt(i));
    if (b == 0x01 || b == 0x02 || (b >= 0x20 && b <= 0x7E)) {
      out += static_cast<char>(b);
    }
  }
  return out;
}

String formatearLineaLcd(const String& texto, bool centrar) {
  String limpio = sanitizarTextoLcd(texto);
  if (limpio.length() > LCD_COLS) {
    limpio = limpio.substring(0, LCD_COLS);
  }
  int faltantes = LCD_COLS - limpio.length();
  if (faltantes <= 0) {
    return limpio;
  }

  String out = "";
  out.reserve(LCD_COLS);
  if (centrar) {
    int izq = faltantes / 2;
    int der = faltantes - izq;
    for (int i = 0; i < izq; i++) out += ' ';
    out += limpio;
    for (int i = 0; i < der; i++) out += ' ';
  } else {
    out = limpio;
    for (int i = 0; i < faltantes; i++) out += ' ';
  }
  return out;
}

void mostrarLcd(const String& linea1, const String& linea2, bool centrar) {
#if LCD_ENABLED
  if (!lcdDisponible || lcd == nullptr) {
    return;
  }
  String l1 = formatearLineaLcd(linea1, centrar);
  String l2 = formatearLineaLcd(linea2, centrar);
  if (l1 == lcdUltimaLinea1 && l2 == lcdUltimaLinea2) {
    return;
  }
  lcd->setCursor(0, 0);
  lcd->print(l1);
  lcd->setCursor(0, 1);
  lcd->print(l2);
  lcdUltimaLinea1 = l1;
  lcdUltimaLinea2 = l2;
#else
  (void)linea1;
  (void)linea2;
  (void)centrar;
#endif
}

void mostrarLcdEstadoReposo() {
  if (WiFi.status() != WL_CONNECTED) {
    mostrarLcd("SIN WIFI", "RECONECTANDO...");
  } else if (!servidorOnline) {
    mostrarLcd("SIN CONEXION", "SERVIDOR OFFLINE");
  } else if (estadoTeclado == TECLADO_INGRESO_PROFE) {
    if (bufferTeclado.length() == 0) {
      mostrarLcd("INICIAR CLASE", "CODIGO:# O QR");
    } else {
      mostrarLcd("INICIAR CLASE", formatearBufferLcd(bufferTeclado), false);
    }
  } else if (estadoTeclado == TECLADO_CERRAR_CLASE) {
    if (bufferTeclado.length() == 0) {
      mostrarLcd("CERRAR CLASE", "CODIGO:# O QR");
    } else {
      mostrarLcd("CERRAR CLASE", formatearBufferLcd(bufferTeclado), false);
    }
  } else if (estadoTeclado == TECLADO_INGRESO_ALUMNO) {
    String titulo = claseActivaSegundaPasada ? "P2 MATRICULA:" : "P1 MATRICULA:";
    if (bufferTeclado.length() == 0) {
      mostrarLcd(titulo, "DIGITE Y [#]");
    } else {
      mostrarLcd(titulo, formatearBufferLcd(bufferTeclado), false);
    }
  } else if (claseActiva) {
    String prefijo = claseActivaSegundaPasada ? "P2:" : "P1:";
    mostrarLcd(prefijo + claseActivaMateria, "MATRICULA# O QR");
  } else {
#if KEYPAD_ENABLED
    mostrarLcd("CONTROL+ ACCESO", "QR O [A] CLASE");
#else
    mostrarLcd("CONTROL+ ACCESO", "ESCANEE SU QR...");
#endif
  }
}

// =============================================================
//                  INDICADORES Y RELEVADOR
// =============================================================
int nivelIndicador(bool encender) {
  return (encender == INDICADOR_ACTIVE_HIGH) ? HIGH : LOW;
}

void setIndicadoresVerdeRojo(bool verdeOn, bool rojoOn) {
  // Interlock de seguridad: nunca encender verde y rojo a la vez (prioridad rojo / fail-safe)
  if (verdeOn && rojoOn) {
    verdeOn = false;
  }
  digitalWrite(LED_VERDE, nivelIndicador(verdeOn));
  digitalWrite(LED_ROJO, nivelIndicador(rojoOn));
}

void inicializarIndicadores() {
  // Fijar nivel apagado ANTES de pinMode(..., OUTPUT) para evitar clics falsos en relés ACTIVE_LOW
  digitalWrite(LED_VERDE, nivelIndicador(false));
  pinMode(LED_VERDE, OUTPUT);

  digitalWrite(LED_ROJO, nivelIndicador(false));
  pinMode(LED_ROJO, OUTPUT);

  digitalWrite(BUZZER_PIN, LOW);
  pinMode(BUZZER_PIN, OUTPUT);

  digitalWrite(LED_ESTADO, LOW);
  pinMode(LED_ESTADO, OUTPUT);

  if (RELAY_PIN >= 0) {
    digitalWrite(RELAY_PIN, RELAY_ACTIVE_HIGH ? LOW : HIGH);
    pinMode(RELAY_PIN, OUTPUT);
  }

  Serial.printf("Indicadores:   Verde=D%d | Rojo=D%d | Polaridad=%s | Tipo=%s | Semaforo=%s\n",
                LED_VERDE,
                LED_ROJO,
                INDICADOR_ACTIVE_HIGH ? "ACTIVE_HIGH" : "ACTIVE_LOW",
                INDICADOR_ES_RELE ? "RELE" : "LED",
                MODO_SEMAFORO_REPOSO ? "SI" : "NO");

  // Autodiagnóstico al arranque (lento y seguro si hay relés, rápido si son LEDs)
  if (INDICADOR_ES_RELE) {
    setIndicadoresVerdeRojo(true, false);
    delay(450);
    setIndicadoresVerdeRojo(false, false);
    delay(150);
    setIndicadoresVerdeRojo(false, true);
    delay(450);
    digitalWrite(LED_ESTADO, HIGH);
    delay(150);
    digitalWrite(LED_ESTADO, LOW);
  } else {
    for (int i = 0; i < 2; i++) {
      setIndicadoresVerdeRojo(true, false);  delay(90);
      setIndicadoresVerdeRojo(false, true);  delay(90);
      setIndicadoresVerdeRojo(false, false);
      digitalWrite(LED_ESTADO, HIGH);        delay(90);
      digitalWrite(LED_ESTADO, LOW);
    }
  }

  aplicarEstadoReposo();
}

void aplicarEstadoReposo() {
  indicadorActivo = false;
  digitalWrite(BUZZER_PIN, LOW);
  setIndicadoresVerdeRojo(false, MODO_SEMAFORO_REPOSO);
  mostrarLcdEstadoReposo();
}

void actualizarTemporizadorIndicadores() {
  if (indicadorActivo && (long)(millis() - indicadorApagarEnMs) >= 0) {
    aplicarEstadoReposo();
  }
}

void activarRelevador() {
  if (RELAY_PIN < 0) {
    return;
  }
  digitalWrite(RELAY_PIN, RELAY_ACTIVE_HIGH ? HIGH : LOW);
  delay(RELAY_PULSE_MS);
  digitalWrite(RELAY_PIN, RELAY_ACTIVE_HIGH ? LOW : HIGH);
}

void indicarAccesoConcedido(const String& tipo, const String& categoria, const String& alumno, const String& estadoAsistencia) {
  Serial.printf("[ACCESO] CONCEDIDO | tipo=%s | categoria=%s | alumno=%s\n",
                tipo.length() > 0 ? tipo.c_str() : "entrada",
                categoria.length() > 0 ? categoria.c_str() : "-",
                alumno.length() > 0 ? alumno.c_str() : "-");
  digitalWrite(BUZZER_PIN, LOW);
  unsigned long inicioMs = millis();
  // Entrada tardia (minuto 3:00-3:59 en la demo): el servidor la registra como falta -> foco rojo
  bool esFalta = (categoria == "asistencia_clase" && estadoAsistencia == "falta");
  setIndicadoresVerdeRojo(!esFalta, esFalta);

  if (categoria == "asistencia_clase") {
    String icono = esFalta ? "\x02 " : "\x01 ";
    String resultado;
    if (tipo == "salida") {
      // Segunda validacion (ventana de salida)
      resultado = esFalta ? "FALTA"
                : (estadoAsistencia == "retardo" ? "CON RETARDO" : "ASIST. COMPLETA");
    } else {
      // Primera validacion (entrada)
      resultado = esFalta ? "FALTA"
                : (estadoAsistencia == "retardo" ? "RETARDO" : "PRESENTE");
    }
    mostrarLcd(icono + (alumno.length() > 0 ? alumno : String(tipo == "salida" ? "SALIDA" : "ENTRADA")), resultado);
  } else if (categoria == "acceso_visita" && tipo == "salida") {
    mostrarLcd("\x01 VISITA OK", "ACCESO FINALIZO");
  } else if (categoria == "acceso_visita") {
    mostrarLcd("\x01 VISITA", "ACREDITADA");
  } else if (tipo == "salida") {
    mostrarLcd("\x01 SALIDA OK", "HASTA PRONTO");
  } else {
    mostrarLcd("\x01 ACCESO", "ACREDITADO");
  }

  if (esFalta) {
    beep(150, 3);
  } else if (tipo == "salida") {
    beep(180, 2);
  } else {
    beep(450, 1);
  }

  if (!esFalta) {
    activarRelevador();
  }

  unsigned long finProgramado = inicioMs + FOCO_VERDE_MS;
  unsigned long ahora = millis();
  if ((long)(finProgramado - ahora) < 400L) {
    finProgramado = ahora + 400UL;
  }
  indicadorActivo = true;
  indicadorApagarEnMs = finProgramado;
}

// El servidor responde "Aun no es hora de salida, espera" cuando el alumno ya
// tiene entrada y todavia no abre la ventana de salida.
bool esEsperaSalida(const String& mensaje) {
  String m = mensaje;
  m.toLowerCase();
  return m.indexOf("hora de salida") >= 0;
}

void indicarReboteLector(const String& detalle, const String& titulo) {
  Serial.println("[ACCESO] REBOTE_LECTOR (anti-rebote / pase duplicado) — espera un momento.");
  digitalWrite(BUZZER_PIN, LOW);
  if (detalle.length() > 0) {
    mostrarLcd(titulo, detalle);
  } else {
    mostrarLcd("ESPERE UN POCO", "QR YA ESCANEADO");
  }

  if (INDICADOR_ES_RELE) {
    // Evita conmutar el relé cada 80 ms: deja el foco rojo fijo brevemente
    unsigned long inicioMs = millis();
    setIndicadoresVerdeRojo(false, true);
    beep(80, 1);
    indicadorActivo = true;
    indicadorApagarEnMs = inicioMs + FOCO_REBOTE_MS;
  } else {
    for (int i = 0; i < 2; i++) {
      setIndicadoresVerdeRojo(false, true);
      delay(80);
      setIndicadoresVerdeRojo(false, false);
      delay(80);
    }
    beep(80, 1);
    delay(400);
    aplicarEstadoReposo();
  }
}

void indicarAccesoDenegado(const String& motivo, const String& categoria) {
  Serial.printf("[ACCESO] DENEGADO | motivo=%s | categoria=%s\n",
                motivo.length() > 0 ? motivo.c_str() : "desconocido",
                categoria.length() > 0 ? categoria.c_str() : "-");
  digitalWrite(BUZZER_PIN, LOW);
  unsigned long inicioMs = millis();
  setIndicadoresVerdeRojo(false, true);

  if (motivo == "visita_fuera_vigencia") {
    mostrarLcd("\x02 ACCESO DENEG.", "FECHA NO VIGENTE");
  } else if (motivo == "expirado") {
    mostrarLcd("\x02 ACCESO DENEG.", "QR EXPIRADO");
  } else if (motivo == "sin_usos_disponibles") {
    mostrarLcd("\x02 ACCESO DENEG.", "ACCESO FINALIZO");
  } else if (motivo == "revocado") {
    mostrarLcd("\x02 ACCESO DENEG.", "QR REVOCADO");
  } else if (motivo == "usuario_inactivo") {
    mostrarLcd("\x02 ACCESO DENEG.", "CUENTA INACTIVA");
  } else if (motivo == "zona_no_autorizada") {
    mostrarLcd("\x02 ACCESO DENEG.", categoria == "asistencia_clase" ? "SOLO ALUMNOS" : "ZONA RESTRINGIDA");
  } else if (motivo == "no_encontrado") {
    mostrarLcd("\x02 ACCESO DENEG.", categoria == "asistencia_clase" ? "MATRICULA INV." : "QR NO VALIDO");
  } else if (motivo == "no_inscrito_clase") {
    mostrarLcd("\x02 ACCESO DENEG.", "NO INSCRITO");
  } else if (motivo == "sin_reserva_activa") {
    mostrarLcd("\x02 ACCESO DENEG.", "SIN RESERVA HOY");
  } else {
    mostrarLcd("\x02 ACCESO DENEG.", "QR NO AUTORIZADO");
  }

  beep(150, 3);

  unsigned long finProgramado = inicioMs + FOCO_ROJO_MS;
  unsigned long ahora = millis();
  if ((long)(finProgramado - ahora) < 400L) {
    finProgramado = ahora + 400UL;
  }
  indicadorActivo = true;
  indicadorApagarEnMs = finProgramado;
}

void indicarAvisoTemporal(const String& linea1, const String& linea2, bool enRojo) {
  digitalWrite(BUZZER_PIN, LOW);
  unsigned long inicioMs = millis();
  setIndicadoresVerdeRojo(false, enRojo ? true : MODO_SEMAFORO_REPOSO);
  mostrarLcd(linea1, linea2);
  beep(enRojo ? 70 : 45, 2);
  indicadorActivo = true;
  indicadorApagarEnMs = inicioMs + FOCO_AVISO_MS;
}

void indicarErrorConMensaje(const String& linea1, const String& linea2) {
  Serial.println("[ERROR] Indicador de falla de red / auth / servidor activado.");
  digitalWrite(BUZZER_PIN, LOW);
  mostrarLcd(linea1, linea2);

  if (INDICADOR_ES_RELE) {
    // 2 pulsos lentos seguros para relé mecánico
    for (int i = 0; i < 2; i++) {
      setIndicadoresVerdeRojo(false, true);
      digitalWrite(BUZZER_PIN, HIGH);
      delay(450);
      setIndicadoresVerdeRojo(false, false);
      digitalWrite(BUZZER_PIN, LOW);
      delay(350);
    }
  } else {
    for (int i = 0; i < 5; i++) {
      setIndicadoresVerdeRojo(false, true);
      digitalWrite(BUZZER_PIN, HIGH);
      delay(100);
      setIndicadoresVerdeRojo(false, false);
      digitalWrite(BUZZER_PIN, LOW);
      delay(100);
    }
  }

  delay(400);
  aplicarEstadoReposo();
}

void indicarError() {
  indicarErrorConMensaje("SIN CONEXION", "REINTENTANDO...");
}

void beep(int duracionMs, int cantidad) {
  for (int i = 0; i < cantidad; i++) {
    digitalWrite(BUZZER_PIN, HIGH);
    delay(duracionMs);
    digitalWrite(BUZZER_PIN, LOW);
    if (i < cantidad - 1) {
      delay(100);
    }
  }
}

void apagarIndicadores() {
  aplicarEstadoReposo();
}

// =============================================================
//                    UTILIDADES
// =============================================================
String obtenerUptime() {
  unsigned long seg = millis() / 1000UL;
  unsigned long min = seg / 60UL;
  unsigned long hr  = min / 60UL;
  seg %= 60UL;
  min %= 60UL;

  char buf[20];
  snprintf(buf, sizeof(buf), "%02lu:%02lu:%02lu", hr, min, seg);
  return String(buf);
}

// =============================================================
//            DIAGNÓSTICO GM65 (al arrancar)
// =============================================================
void diagnosticarGM65() {
  Serial.println("\n--- DIAGNOSTICO GM65 (UART2) ---");
  limpiarBufferGM65();

  // Protocolo serial GM65: trigger scan / ping interno
  uint8_t cmdTrigger[]  = {0x7E, 0x00, 0x08, 0x01, 0x00, 0x02, 0xAB, 0xCD};
  uint8_t cmdContinuo[] = {0x7E, 0x00, 0x0D, 0x00, 0x00, 0x01, 0xAB, 0xCD};

  Serial2.write(cmdTrigger, sizeof(cmdTrigger));
  unsigned long espera = millis();
  int bytesRecibidos = 0;

  while (millis() - espera < 1500) {
    if (Serial2.available()) {
      Serial2.read();
      bytesRecibidos++;
    }
    delay(10);
  }

  if (bytesRecibidos > 0) {
    gm65BaudActivo = GM65_BAUD;
    Serial.printf("[GM65] Detectado a %lu baud (%d bytes ACK).\n", gm65BaudActivo, bytesRecibidos);
    Serial2.write(cmdContinuo, sizeof(cmdContinuo));
    delay(250);
    limpiarBufferGM65();
    return;
  }

  Serial.println("[GM65] Sin respuesta a 9600 baud, probando 115200 baud...");
  Serial2.end();
  Serial2.begin(115200, SERIAL_8N1, GM65_RX_PIN, GM65_TX_PIN);
  Serial2.write(cmdTrigger, sizeof(cmdTrigger));

  espera = millis();
  bytesRecibidos = 0;
  while (millis() - espera < 1200) {
    if (Serial2.available()) {
      Serial2.read();
      bytesRecibidos++;
    }
    delay(10);
  }

  if (bytesRecibidos > 0) {
    gm65BaudActivo = 115200;
    Serial.printf("[GM65] Detectado a 115200 baud (%d bytes ACK).\n", bytesRecibidos);
    Serial2.write(cmdContinuo, sizeof(cmdContinuo));
    delay(250);
  } else {
    gm65BaudActivo = GM65_BAUD;
    Serial.println("[GM65] Sin respuesta ACK en boot (si ya está en modo UART continuo funcionará al escanear).");
    Serial2.end();
    Serial2.begin(GM65_BAUD, SERIAL_8N1, GM65_RX_PIN, GM65_TX_PIN);
  }

  limpiarBufferGM65();
}
