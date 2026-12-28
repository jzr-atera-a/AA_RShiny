# R/sims.R - interactive engineering simulators (the "Simulador" tab), after the Plotly simulators of AgentForge Academy.
# A simulator is data plus one function: sliders (P), and f(p) -> list(plot = plotly, stats = character, warn = optional).
# The tab shows the sliders, the chart, a "Calculado por la app" panel and a "C\u00f3mo leerlo" panel.

P <- function(id, label, min, max, value, step = NULL, unit = "") list(id = id, label = label, min = min, max = max, value = value, step = step %||% signif((max - min) / 100, 2), unit = unit)
SIM <- function(id, title, desc, params, f, notes = character(0)) list(id = id, title = title, desc = desc, params = params, f = f, notes = notes)
SB <- "#2563EB"; SD <- "#111827"; SG <- "#8E99AB"; SL <- "#7FA2F7"; SA <- "#D97706"
sl <- function(p, xt, yt, ...) plotly::layout(p, xaxis = list(title = xt, gridcolor = "#E2E6EC", zeroline = FALSE), yaxis = list(title = yt, gridcolor = "#E2E6EC", zeroline = FALSE),
  font = list(family = "Inter, system-ui, sans-serif", size = 12, color = SD), legend = list(orientation = "h", y = -0.2), margin = list(l = 60, r = 20, t = 20, b = 50),
  paper_bgcolor = "rgba(0,0,0,0)", plot_bgcolor = "rgba(0,0,0,0)", hovermode = "x unified", ...) |> plotly::config(displaylogo = FALSE)
sfmt <- function(x, d = 3) formatC(signif(x, d), format = "fg", big.mark = " ", digits = d)
lines_plot <- function(x, ys, cols = c(SB, SD, SL, SG, SA), dash = NULL, xt = "", yt = "") {
  p <- plotly::plot_ly()
  for (k in seq_along(ys)) p <- plotly::add_lines(p, x = x, y = ys[[k]], name = names(ys)[k], line = list(color = cols[(k - 1) %% length(cols) + 1], width = 2.6, dash = dash[k] %||% "solid"))
  sl(p, xt, yt)
}
step_info <- function(t, y) { yf <- tail(y, 1); pk <- max(y); os <- if (yf != 0) max(0, 100 * (pk - yf) / abs(yf)) else 0
  out <- abs(y - yf) > 0.02 * abs(yf); ts <- if (any(out)) t[max(which(out))] else 0
  tr <- tryCatch(t[which(y >= 0.9 * yf)[1]] - t[which(y >= 0.1 * yf)[1]], error = function(e) NA); list(yf = yf, os = os, ts = ts, tr = tr) }

SIMS <- list(
SIM("proj", "Tiro parab\u00f3lico", "Trayectoria de un proyectil con y sin resistencia del aire (arrastre lineal).",
  list(P("v0", "Velocidad inicial", 1, 60, 25, 1, "m/s"), P("ang", "\u00c1ngulo", 5, 85, 45, 1, "\u00b0"), P("k", "Coef. de arrastre k/m", 0, 0.5, 0.1, 0.01, "1/s")),
  function(p) { g <- 9.81; th <- p$ang * pi / 180; vx <- p$v0 * cos(th); vy <- p$v0 * sin(th)
    tf <- 2 * vy / g; t <- seq(0, tf, length.out = 300); x0 <- vx * t; y0 <- vy * t - g * t^2 / 2
    k <- max(p$k, 1e-6); t2 <- seq(0, tf * 1.2, length.out = 400); x1 <- vx / k * (1 - exp(-k * t2)); y1 <- (vy + g / k) / k * (1 - exp(-k * t2)) - g * t2 / k
    ok <- y1 >= 0; ok[1] <- TRUE; R1 <- max(x1[ok])
    list(plot = sl(plotly::add_lines(plotly::add_lines(plotly::plot_ly(), x = x0, y = y0, name = "Sin aire", line = list(color = SB, width = 2.6)),
                                     x = x1[ok], y = y1[ok], name = "Con arrastre", line = list(color = SD, width = 2.6, dash = "dash")), "x (m)", "y (m)"),
         stats = c(paste0("Alcance sin aire: R = v\u2080\u00b2 sen 2\u03b8 / g = ", sfmt(p$v0^2 * sin(2 * th) / g), " m"), paste0("Altura m\u00e1xima: ", sfmt(vy^2 / (2 * g)), " m"),
                   paste0("Tiempo de vuelo: ", sfmt(tf), " s"), paste0("Alcance con arrastre: ", sfmt(R1), " m (", sfmt(100 * (1 - R1 / (p$v0^2 * sin(2 * th) / g)), 2), " % menos)"))) },
  c("Sin aire, el alcance m\u00e1ximo est\u00e1 en 45\u00b0; con arrastre, el \u00e1ngulo \u00f3ptimo baja.", "La l\u00ednea punteada integra m\u00b7a = \u2212mg \u2212 k\u00b7m\u00b7v.")),
SIM("shm", "Masa-resorte-amortiguador", "Respuesta libre de m\u1e8d + c\u1e8b + kx = 0 desde un desplazamiento inicial.",
  list(P("m", "Masa m", 0.1, 10, 1, 0.1, "kg"), P("k", "Rigidez k", 1, 200, 40, 1, "N/m"), P("c", "Amortiguamiento c", 0, 30, 2, 0.1, "N\u00b7s/m"), P("x0", "Desplazamiento inicial", 0.01, 0.5, 0.1, 0.01, "m")),
  function(p) { wn <- sqrt(p$k / p$m); z <- p$c / (2 * sqrt(p$k * p$m)); t <- seq(0, max(3, 12 / wn * (1 + 2 * (z > 1))), length.out = 600)
    x <- if (z < 1) { wd <- wn * sqrt(1 - z^2); p$x0 * exp(-z * wn * t) * (cos(wd * t) + z / sqrt(1 - z^2) * sin(wd * t)) } else if (abs(z - 1) < 1e-9) p$x0 * (1 + wn * t) * exp(-wn * t) else {
      r1 <- -wn * (z - sqrt(z^2 - 1)); r2 <- -wn * (z + sqrt(z^2 - 1)); A <- p$x0 * r2 / (r2 - r1); A * exp(r1 * t) + (p$x0 - A) * exp(r2 * t) }
    env <- p$x0 * exp(-z * wn * t)
    list(plot = lines_plot(t, list("x(t)" = x, "Envolvente" = env, " " = -env), cols = c(SB, SG, SG), dash = c("solid", "dot", "dot"), xt = "t (s)", yt = "x (m)"),
         stats = c(paste0("\u03c9n = \u221a(k/m) = ", sfmt(wn), " rad/s (", sfmt(wn / (2 * pi)), " Hz)"), paste0("\u03b6 = c / (2\u221a(km)) = ", sfmt(z)),
                   paste0("R\u00e9gimen: ", if (z < 1) "subamortiguado" else if (abs(z - 1) < 0.01) "cr\u00edticamente amortiguado" else "sobreamortiguado"),
                   if (z < 1) paste0("Periodo amortiguado: ", sfmt(2 * pi / (wn * sqrt(1 - z^2))), " s"))) },
  c("Con \u03b6 < 1 oscila dentro de la envolvente e^(\u2212\u03b6\u03c9n t).", "Con c = 2\u221a(km) regresa lo m\u00e1s r\u00e1pido posible sin oscilar.")),
SIM("rc", "Circuito RC: carga y descarga", "Voltaje del capacitor cuando se conecta (y despu\u00e9s se desconecta) una fuente de CD.",
  list(P("V", "Fuente V", 1, 24, 12, 0.5, "V"), P("R", "Resistencia R", 0.1, 100, 10, 0.1, "k\u03a9"), P("C", "Capacitancia C", 1, 1000, 100, 1, "\u00b5F")),
  function(p) { tau <- p$R * 1e3 * p$C * 1e-6; t <- seq(0, 10 * tau, length.out = 500); vc <- ifelse(t < 5 * tau, p$V * (1 - exp(-t / tau)), p$V * (1 - exp(-5)) * exp(-(t - 5 * tau) / tau))
    ic <- c(diff(vc) / diff(t), NA) * p$C * 1e-6 * 1e3
    list(plot = lines_plot(t * 1e3, list("v_C (V)" = vc, "i (mA)" = ic), xt = "t (ms)", yt = "v (V) \u00b7 i (mA)"),
         stats = c(paste0("\u03c4 = RC = ", sfmt(tau * 1e3), " ms"), paste0("En t = \u03c4 el capacitor llega al 63.2 %: ", sfmt(0.632 * p$V), " V"),
                   paste0("En 5\u03c4 (", sfmt(5 * tau * 1e3), " ms) se considera cargado: 99.3 %"), paste0("Corriente inicial V/R = ", sfmt(p$V / p$R), " mA"),
                   paste0("Energ\u00eda almacenada \u00bdCV\u00b2 = ", sfmt(0.5 * p$C * 1e-6 * p$V^2 * 1e3), " mJ"))) },
  c("La fuente se desconecta en t = 5\u03c4 y el capacitor se descarga por la misma R.", "La corriente salta al conectar y cae exponencialmente: el capacitor se opone a cambios bruscos de voltaje.")),
SIM("rlc", "RLC serie: respuesta en frecuencia", "Magnitud y fase del voltaje en la resistencia (filtro pasabanda) con la frecuencia.",
  list(P("R", "R", 1, 500, 50, 1, "\u03a9"), P("L", "L", 0.1, 100, 10, 0.1, "mH"), P("C", "C", 0.01, 10, 1, 0.01, "\u00b5F")),
  function(p) { L <- p$L * 1e-3; C <- p$C * 1e-6; f0 <- 1 / (2 * pi * sqrt(L * C)); f <- 10^seq(log10(f0) - 2, log10(f0) + 2, length.out = 500); w <- 2 * pi * f
    H <- p$R / (p$R + 1i * (w * L - 1 / (w * C))); Q <- sqrt(L / C) / p$R
    pl <- plotly::subplot(lines_plot(f, list("|H| (dB)" = 20 * log10(Mod(H))), xt = "f (Hz)", yt = "dB") |> plotly::layout(xaxis = list(type = "log")),
                          lines_plot(f, list("Fase (\u00b0)" = Arg(H) * 180 / pi), cols = SD, xt = "f (Hz)", yt = "\u00b0") |> plotly::layout(xaxis = list(type = "log")), nrows = 2, shareX = TRUE, titleY = TRUE)
    list(plot = pl, stats = c(paste0("Resonancia f\u2080 = 1/(2\u03c0\u221aLC) = ", sfmt(f0), " Hz"), paste0("Factor de calidad Q = \u221a(L/C)/R = ", sfmt(Q)),
                              paste0("Ancho de banda f\u2080/Q = ", sfmt(f0 / Q), " Hz"), paste0("En f\u2080, X_L = X_C = ", sfmt(2 * pi * f0 * L), " \u03a9: la impedancia es solo R"))) },
  c("Arriba: ganancia en decibeles; abajo: fase. En resonancia la fase cruza 0\u00b0.", "Subir R ensancha la banda (baja Q).")),
SIM("rect", "Rectificador con filtro capacitivo", "Onda completa de 60 Hz, diodos reales (0.7 V) y un capacitor que sostiene el voltaje entre picos.",
  list(P("Vp", "Pico del secundario", 5, 40, 15, 0.5, "V"), P("RL", "Carga R_L", 0.05, 5, 1, 0.05, "k\u03a9"), P("C", "Capacitor C", 10, 4700, 470, 10, "\u00b5F")),
  function(p) { f <- 60; t <- seq(0, 3 / f, length.out = 1200); vin <- pmax(abs(p$Vp * sin(2 * pi * f * t)) - 1.4, 0); tau <- p$RL * 1e3 * p$C * 1e-6
    vo <- numeric(length(t)); vo[1] <- vin[1]; for (i in 2:length(t)) { dec <- vo[i - 1] * exp(-(t[i] - t[i - 1]) / tau); vo[i] <- max(vin[i], dec) }
    vpk <- p$Vp - 1.4; vr <- vpk / (2 * f * p$RL * 1e3 * p$C * 1e-6)
    list(plot = lines_plot(t * 1e3, list("Rectificada |v|" = vin, "Salida filtrada" = vo), cols = c(SG, SB), dash = c("dot", "solid"), xt = "t (ms)", yt = "V"),
         stats = c(paste0("Pico de salida: V\u209a \u2212 2\u00b70.7 = ", sfmt(vpk), " V"), paste0("Rizo aprox. V\u1d63 = V\u209a/(2fR_LC) = ", sfmt(vr), " V"),
                   paste0("Voltaje medio \u2248 ", sfmt(vpk - vr / 2), " V"), paste0("Corriente de carga \u2248 ", sfmt((vpk - vr / 2) / p$RL), " mA"))) },
  c("El capacitor se recarga cerca de cada pico y se descarga por la carga entre picos.", "M\u00e1s C o menos corriente de carga = menos rizo.")),
SIM("opamp", "Amplificador operacional", "Configuraciones inversora y no inversora con saturaci\u00f3n en los rieles de alimentaci\u00f3n.",
  list(P("Rf", "R_f", 1, 100, 20, 1, "k\u03a9"), P("Ri", "R_i", 1, 100, 10, 1, "k\u03a9"), P("A", "Amplitud de entrada", 0.05, 5, 1, 0.05, "V"), P("Vcc", "Rieles \u00b1Vcc", 5, 15, 12, 0.5, "V")),
  function(p) { t <- seq(0, 2e-3, length.out = 500); vi <- p$A * sin(2 * pi * 1000 * t); gi <- -p$Rf / p$Ri; gn <- 1 + p$Rf / p$Ri
    vs <- p$Vcc - 1.5; clip <- function(v) pmin(pmax(v, -vs), vs)
    list(plot = lines_plot(t * 1e3, list("Entrada" = vi, "Inversor" = clip(gi * vi), "No inversor" = clip(gn * vi)), cols = c(SG, SB, SD), xt = "t (ms)", yt = "V"),
         stats = c(paste0("Ganancia inversora \u2212R_f/R_i = ", sfmt(gi)), paste0("Ganancia no inversora 1 + R_f/R_i = ", sfmt(gn)),
                   paste0("Salida m\u00e1xima \u2248 \u00b1", sfmt(vs), " V"), if (abs(gn * p$A) > vs) "La salida no inversora se recorta: sat\u00faa en los rieles" else "Sin saturaci\u00f3n")) },
  c("El amplificador ideal mantiene v+ = v\u2212 gracias a la realimentaci\u00f3n negativa.", "Si la salida pide m\u00e1s voltaje que los rieles, se recorta.")),
SIM("pid", "Control PID de una planta de segundo orden", "Lazo cerrado con G(s) = \u03c9n\u00b2/(s\u00b2 + 2\u03b6\u03c9n s + \u03c9n\u00b2) y un PID; respuesta a un escal\u00f3n unitario.",
  list(P("Kp", "Kp", 0, 20, 2, 0.1), P("Ki", "Ki", 0, 20, 1, 0.1), P("Kd", "Kd", 0, 5, 0.2, 0.05), P("z", "\u03b6 de la planta", 0.05, 2, 0.3, 0.05), P("wn", "\u03c9n de la planta", 0.5, 10, 2, 0.1, "rad/s")),
  function(p) { dt <- 0.002; t <- seq(0, 15, by = dt); x <- 0; v <- 0; I <- 0; ep <- 1; y <- u <- numeric(length(t))
    for (i in seq_along(t)) { e <- 1 - x; I <- I + e * dt; D <- (e - ep) / dt; if (i == 1) D <- 0; ep <- e
      uu <- max(-50, min(50, p$Kp * e + p$Ki * I + p$Kd * D)); a <- p$wn^2 * (uu - x) - 2 * p$z * p$wn * v; v <- v + a * dt; x <- x + v * dt; y[i] <- x; u[i] <- uu }
    s <- step_info(t, y); ol <- { xo <- 0; vo <- 0; yo <- numeric(length(t)); for (i in seq_along(t)) { a <- p$wn^2 * (1 - xo) - 2 * p$z * p$wn * vo; vo <- vo + a * dt; xo <- xo + vo * dt; yo[i] <- xo }; yo }
    list(plot = lines_plot(t, list("Lazo cerrado y(t)" = y, "Planta sin control" = ol, "Referencia" = rep(1, length(t))), cols = c(SB, SG, SD), dash = c("solid", "dot", "dash"), xt = "t (s)", yt = "salida"),
         stats = c(paste0("Valor final: ", sfmt(s$yf), " (error en estado estable ", sfmt(100 * (1 - s$yf), 2), " %)"), paste0("Sobreimpulso: ", sfmt(s$os, 2), " %"),
                   paste0("Tiempo de establecimiento (2 %): ", sfmt(s$ts), " s"), paste0("Tiempo de subida (10\u201390 %): ", sfmt(s$tr), " s"), paste0("Esfuerzo de control m\u00e1ximo: ", sfmt(max(abs(u)))))) },
  c("La acci\u00f3n integral (Ki) elimina el error en estado estable; la derivativa (Kd) amortigua el sobreimpulso.", "Demasiada Kp o Ki vuelve el lazo oscilatorio o inestable.")),
SIM("sampling", "Muestreo y retenci\u00f3n de orden cero", "Una se\u00f1al senoidal muestreada y reconstruida con ZOH; comprueba el teorema de Nyquist y el aliasing.",
  list(P("f", "Frecuencia de la se\u00f1al", 1, 50, 5, 0.5, "Hz"), P("fs", "Frecuencia de muestreo", 2, 200, 40, 1, "Hz")),
  function(p) { t <- seq(0, 1, length.out = 2000); x <- sin(2 * pi * p$f * t); ts <- seq(0, 1, by = 1 / p$fs); xs <- sin(2 * pi * p$f * ts)
    zoh <- xs[pmin(length(xs), floor(t * p$fs) + 1)]; fa <- abs(p$f - p$fs * round(p$f / p$fs))
    pl <- plotly::add_markers(lines_plot(t, list("Se\u00f1al continua" = x, "Reconstrucci\u00f3n ZOH" = zoh), cols = c(SG, SB), xt = "t (s)", yt = "x"), x = ts, y = xs, name = "Muestras", marker = list(color = SD, size = 6))
    list(plot = pl, stats = c(paste0("Frecuencia de Nyquist fs/2 = ", sfmt(p$fs / 2), " Hz"), if (p$f > p$fs / 2) paste0("ALIASING: la se\u00f1al aparece como ", sfmt(fa), " Hz") else "Sin aliasing: f < fs/2",
                              paste0("Muestras por periodo: ", sfmt(p$fs / p$f)), paste0("Retardo medio del ZOH: T/2 = ", sfmt(500 / p$fs), " ms"))) },
  c("Con menos de dos muestras por periodo la se\u00f1al reconstruida tiene otra frecuencia (alias).", "En control digital se muestrea de 10 a 30 veces m\u00e1s r\u00e1pido que el ancho de banda del lazo.")),
SIM("dcmotor", "Motor de CD de im\u00e1n permanente", "Curvas de par-velocidad, corriente, potencia y eficiencia a voltaje constante.",
  list(P("V", "Voltaje V", 6, 48, 24, 1, "V"), P("R", "Resistencia de armadura R", 0.1, 5, 1, 0.1, "\u03a9"), P("K", "Constante K (Kt = Ke)", 0.01, 0.5, 0.05, 0.005, "N\u00b7m/A")),
  function(p) { Tst <- p$K * p$V / p$R; T <- seq(0, Tst, length.out = 300); w <- (p$V - T * p$R / p$K) / p$K; I <- T / p$K; Pm <- T * w; eff <- ifelse(I > 0, Pm / (p$V * I), 0)
    pl <- lines_plot(T, list("Velocidad (rad/s)" = w, "Potencia mec. (W)" = Pm, "Eficiencia \u00d7100" = 100 * eff), cols = c(SB, SD, SA), xt = "Par T (N\u00b7m)", yt = "")
    list(plot = pl, stats = c(paste0("Velocidad en vac\u00edo: V/K = ", sfmt(p$V / p$K), " rad/s (", sfmt(p$V / p$K * 60 / (2 * pi)), " rpm)"), paste0("Par de arranque: KV/R = ", sfmt(Tst), " N\u00b7m"),
                              paste0("Corriente de arranque: V/R = ", sfmt(p$V / p$R), " A"), paste0("Potencia m\u00e1xima (a mitad del par): ", sfmt(max(Pm)), " W"), paste0("Eficiencia m\u00e1xima: ", sfmt(100 * max(eff), 2), " %"))) },
  c("La velocidad cae en l\u00ednea recta con el par; la potencia es m\u00e1xima a la mitad del par de arranque.", "La eficiencia m\u00e1xima ocurre con poca carga, lejos del punto de potencia m\u00e1xima.")),
SIM("beam", "Viga simplemente apoyada con carga puntual", "Reacciones, cortante, momento flector y deflexi\u00f3n (Euler\u2013Bernoulli).",
  list(P("L", "Claro L", 1, 10, 4, 0.1, "m"), P("Pk", "Carga P", 0.5, 50, 10, 0.5, "kN"), P("a", "Posici\u00f3n de la carga a/L", 0.05, 0.95, 0.5, 0.05), P("EI", "Rigidez EI", 100, 20000, 4000, 100, "kN\u00b7m\u00b2")),
  function(p) { a <- p$a * p$L; b <- p$L - a; x <- seq(0, p$L, length.out = 400); RA <- p$Pk * b / p$L; RB <- p$Pk * a / p$L
    V <- ifelse(x < a, RA, RA - p$Pk); M <- ifelse(x < a, RA * x, RA * x - p$Pk * (x - a))
    y <- ifelse(x < a, -p$Pk * b * x * (p$L^2 - b^2 - x^2) / (6 * p$EI * p$L), -p$Pk * a * (p$L - x) * (p$L^2 - a^2 - (p$L - x)^2) / (6 * p$EI * p$L))
    pl <- plotly::subplot(lines_plot(x, list("Cortante V (kN)" = V), xt = "", yt = "kN"), lines_plot(x, list("Momento M (kN\u00b7m)" = M), cols = SD, xt = "", yt = "kN\u00b7m"),
                          lines_plot(x, list("Deflexi\u00f3n (mm)" = 1000 * y), cols = SA, xt = "x (m)", yt = "mm"), nrows = 3, shareX = TRUE, titleY = TRUE)
    list(plot = pl, stats = c(paste0("Reacciones: R_A = Pb/L = ", sfmt(RA), " kN; R_B = Pa/L = ", sfmt(RB), " kN"), paste0("Momento m\u00e1ximo Pab/L = ", sfmt(max(M)), " kN\u00b7m bajo la carga"),
                              paste0("Deflexi\u00f3n m\u00e1xima: ", sfmt(1000 * max(abs(y))), " mm en x = ", sfmt(x[which.max(abs(y))]), " m"), paste0("Relaci\u00f3n L/\u03b4: ", sfmt(p$L / max(abs(y))), " (l\u00edmite t\u00edpico L/360)"))) },
  c("El cortante salta en la carga; el momento es m\u00e1ximo donde el cortante cambia de signo.", "La deflexi\u00f3n crece con L\u00b3: duplicar el claro la multiplica por ocho.")),
SIM("fourbar", "Mecanismo de cuatro barras", "Posici\u00f3n del balanc\u00edn (barra 4) para una vuelta completa de la manivela; criterio de Grashof.",
  list(P("a", "Manivela a", 1, 10, 3, 0.1, "cm"), P("b", "Acoplador b", 1, 15, 8, 0.1, "cm"), P("c", "Balanc\u00edn c", 1, 15, 6, 0.1, "cm"), P("d", "Bancada d", 1, 15, 9, 0.1, "cm")),
  function(p) { th <- seq(0, 2 * pi, length.out = 361); K1 <- p$d / p$a; K2 <- p$d / p$c; K3 <- (p$a^2 - p$b^2 + p$c^2 + p$d^2) / (2 * p$a * p$c)
    A <- cos(th) - K1 - K2 * cos(th) + K3; B <- -2 * sin(th); C <- K1 - (K2 + 1) * cos(th) + K3; disc <- B^2 - 4 * A * C
    th4 <- ifelse(disc >= 0, 2 * atan((-B - sqrt(pmax(disc, 0))) / (2 * A)), NA) * 180 / pi
    L <- sort(c(p$a, p$b, p$c, p$d)); gr <- L[1] + L[4] <= L[2] + L[3]
    list(plot = lines_plot(th * 180 / pi, list("\u03b8\u2084 balanc\u00edn (\u00b0)" = th4), xt = "\u03b8\u2082 manivela (\u00b0)", yt = "\u00b0"),
         stats = c(paste0("Grashof: s + l = ", sfmt(L[1] + L[4]), " vs p + q = ", sfmt(L[2] + L[3]), " \u2192 ", if (gr) "s\u00ed cumple (al menos una barra gira completa)" else "no cumple (triple balanc\u00edn)"),
                   paste0("Barra m\u00e1s corta: ", c("a", "b", "c", "d")[which.min(c(p$a, p$b, p$c, p$d))], if (gr && which.min(c(p$a, p$b, p$c, p$d)) == 1) " \u2192 manivela-balanc\u00edn" else ""),
                   if (any(is.na(th4))) paste0("La manivela no puede dar la vuelta: ", sum(is.na(th4)), " posiciones imposibles") else paste0("Oscilaci\u00f3n del balanc\u00edn: ", sfmt(diff(range(th4, na.rm = TRUE))), "\u00b0"))) },
  c("Ecuaci\u00f3n de Freudenstein resuelta para el lazo abierto.", "Huecos en la curva = posiciones que el mecanismo no puede alcanzar.")),
SIM("wall", "Conducci\u00f3n en una pared compuesta", "Perfil de temperatura en una pared de dos capas con convecci\u00f3n en ambos lados (resistencias t\u00e9rmicas en serie).",
  list(P("Ti", "Temperatura interior", 0, 200, 80, 1, "\u00b0C"), P("To", "Temperatura exterior", -20, 40, 10, 1, "\u00b0C"), P("L1", "Espesor capa 1", 1, 30, 10, 1, "cm"),
       P("k1", "k capa 1", 0.02, 50, 0.8, 0.01, "W/m\u00b7K"), P("L2", "Espesor aislante", 0, 20, 5, 0.5, "cm"), P("k2", "k aislante", 0.02, 1, 0.04, 0.01, "W/m\u00b7K")),
  function(p) { hi <- 10; ho <- 25; R <- c(1 / hi, p$L1 / 100 / p$k1, p$L2 / 100 / p$k2, 1 / ho); q <- (p$Ti - p$To) / sum(R); Tn <- p$Ti - q * cumsum(c(0, R))
    x <- c(-2, 0, p$L1, p$L1 + p$L2, p$L1 + p$L2 + 2)
    list(plot = sl(plotly::add_trace(plotly::plot_ly(), x = x, y = Tn, type = "scatter", mode = "lines+markers", name = "T (\u00b0C)", line = list(color = SB, width = 3), marker = list(color = SD, size = 8)), "x (cm)", "T (\u00b0C)"),
         stats = c(paste0("Flujo de calor q = \u0394T/\u03a3R = ", sfmt(q), " W/m\u00b2"), paste0("Resistencia total: ", sfmt(sum(R)), " m\u00b2K/W"),
                   paste0("Temperatura de la cara interior: ", sfmt(Tn[2]), " \u00b0C"), paste0("El aislante aporta ", sfmt(100 * R[3] / sum(R), 2), " % de la resistencia"))) },
  c("En cada capa la ca\u00edda de temperatura es proporcional a su resistencia L/k.", "Unos cent\u00edmetros de aislante dominan la resistencia total.")),
SIM("pipe", "Flujo en una tuber\u00eda", "Reynolds, factor de fricci\u00f3n (Swamee\u2013Jain) y ca\u00edda de presi\u00f3n de Darcy\u2013Weisbach para agua.",
  list(P("Q", "Caudal", 0.1, 20, 2, 0.1, "L/s"), P("D", "Di\u00e1metro", 10, 200, 50, 1, "mm"), P("L", "Longitud", 1, 500, 100, 1, "m"), P("e", "Rugosidad", 0.001, 1, 0.05, 0.001, "mm")),
  function(p) { rho <- 998; mu <- 1e-3; D <- p$D / 1000; A <- pi * D^2 / 4; Qs <- seq(0.05, max(p$Q * 2, 1), length.out = 200) / 1000
    fr <- function(Re) ifelse(Re < 2300, 64 / Re, 0.25 / log10(p$e / 1000 / (3.7 * D) + 5.74 / Re^0.9)^2)
    dp <- function(Q) { V <- Q / A; Re <- rho * V * D / mu; fr(Re) * p$L / D * rho * V^2 / 2 }
    V <- p$Q / 1000 / A; Re <- rho * V * D / mu
    list(plot = lines_plot(Qs * 1000, list("\u0394p (kPa)" = dp(Qs) / 1000), xt = "Q (L/s)", yt = "kPa") |> plotly::add_markers(x = p$Q, y = dp(p$Q / 1000) / 1000, name = "Punto de operaci\u00f3n", marker = list(color = SA, size = 11)),
         stats = c(paste0("Velocidad media: ", sfmt(V), " m/s"), paste0("Re = \u03c1VD/\u03bc = ", sfmt(Re), " \u2192 ", if (Re < 2300) "laminar" else if (Re < 4000) "transici\u00f3n" else "turbulento"),
                   paste0("Factor de fricci\u00f3n f = ", sfmt(fr(Re))), paste0("Ca\u00edda de presi\u00f3n: ", sfmt(dp(p$Q / 1000) / 1000), " kPa (", sfmt(dp(p$Q / 1000) / (rho * 9.81)), " m de columna)"),
                   paste0("Potencia de bombeo: ", sfmt(dp(p$Q / 1000) * p$Q / 1000), " W"))) },
  c("En flujo turbulento la p\u00e9rdida crece casi con el cuadrado del caudal.", "Reducir el di\u00e1metro a la mitad multiplica la p\u00e9rdida por unas 32 veces.")),
SIM("clt", "Distribuci\u00f3n de medias muestrales", "Simulaci\u00f3n del teorema del l\u00edmite central a partir de una poblaci\u00f3n exponencial (asim\u00e9trica).",
  list(P("n", "Tama\u00f1o de muestra n", 1, 100, 5, 1), P("m", "Muestras simuladas", 100, 5000, 2000, 100), P("seed", "Semilla", 1, 50, 7, 1)),
  function(p) { set.seed(p$seed); xb <- colMeans(matrix(rexp(p$n * p$m, 1), nrow = p$n)); xs <- seq(min(xb), max(xb), length.out = 200)
    pl <- sl(plotly::add_lines(plotly::add_histogram(plotly::plot_ly(), x = xb, histnorm = "probability density", name = "Medias simuladas", marker = list(color = SL)),
                               x = xs, y = dnorm(xs, 1, 1 / sqrt(p$n)), name = "Normal te\u00f3rica", line = list(color = SD, width = 2.6)), "media muestral", "densidad")
    list(plot = pl, stats = c(paste0("Media de las medias: ", sfmt(mean(xb)), " (te\u00f3rica 1)"), paste0("Desviaci\u00f3n est\u00e1ndar: ", sfmt(sd(xb)), " (te\u00f3rica \u03c3/\u221an = ", sfmt(1 / sqrt(p$n)), ")"),
                              paste0("Asimetr\u00eda: ", sfmt(mean((xb - mean(xb))^3) / sd(xb)^3), " (la normal tiene 0)"), paste0("Intervalo del 95 %: ", sfmt(quantile(xb, 0.025)), " a ", sfmt(quantile(xb, 0.975))))) },
  c("La poblaci\u00f3n es muy asim\u00e9trica, pero con n \u2265 30 las medias ya parecen normales.", "El error est\u00e1ndar se reduce con \u221an: cuadruplicar n lo reduce a la mitad.")),
SIM("spc", "Gr\u00e1fica de control X\u0304-R y capacidad", "Subgrupos de un proceso con un corrimiento de la media; l\u00edmites de control y Cp/Cpk frente a la especificaci\u00f3n.",
  list(P("mu", "Media del proceso", 9.9, 10.1, 10, 0.005, "mm"), P("sd", "Desviaci\u00f3n del proceso", 0.005, 0.06, 0.02, 0.001, "mm"), P("shift", "Corrimiento desde el subgrupo 16", 0, 0.06, 0.03, 0.002, "mm"),
       P("tol", "Tolerancia \u00b1", 0.02, 0.15, 0.06, 0.005, "mm")),
  function(p) { set.seed(11); k <- 25; n <- 5; X <- matrix(rnorm(k * n, p$mu, p$sd), k); X[16:k, ] <- X[16:k, ] + p$shift
    xb <- rowMeans(X); R <- apply(X, 1, function(r) diff(range(r))); xbb <- mean(xb[1:15]); Rb <- mean(R[1:15]); A2 <- 0.577
    ucl <- xbb + A2 * Rb; lcl <- xbb - A2 * Rb; out <- which(xb > ucl | xb < lcl); s <- Rb / 2.326
    Cp <- 2 * p$tol / (6 * s); Cpk <- min(10 + p$tol - p$mu, p$mu - (10 - p$tol)) / (3 * s)
    pl <- lines_plot(1:k, list("X\u0304" = xb, "LSC" = rep(ucl, k), "LC" = rep(xbb, k), "LIC" = rep(lcl, k)), cols = c(SB, SA, SD, SA), dash = c("solid", "dash", "dot", "dash"), xt = "subgrupo", yt = "mm")
    if (length(out)) pl <- plotly::add_markers(pl, x = out, y = xb[out], name = "Fuera de control", marker = list(color = "#B91C1C", size = 10))
    list(plot = pl, stats = c(paste0("L\u00edmites (de los subgrupos 1\u201315): ", sfmt(lcl, 5), " a ", sfmt(ucl, 5), " mm"), paste0("R\u0304 = ", sfmt(Rb), " mm; \u03c3 estimada R\u0304/d\u2082 = ", sfmt(s), " mm"),
                              paste0("Cp = ", sfmt(Cp), "; Cpk = ", sfmt(Cpk), if (Cpk < 1.33) " (por debajo de 1.33: proceso poco capaz)" else " (capaz)"),
                              paste0("Puntos fuera de control: ", length(out), if (length(out)) paste0(" (subgrupos ", paste(out, collapse = ", "), ")") else ""))) },
  c("Los l\u00edmites se calculan con el proceso estable (subgrupos 1\u201315) y luego vigilan el resto.", "Cp mide la dispersi\u00f3n; Cpk adem\u00e1s castiga que la media no est\u00e9 centrada.")),
SIM("npv", "Valor presente neto y TIR", "Proyecto con una inversi\u00f3n inicial y flujos anuales constantes con crecimiento; VPN contra la tasa de descuento.",
  list(P("I0", "Inversi\u00f3n inicial", 10, 1000, 250, 5, "miles $"), P("F1", "Flujo del a\u00f1o 1", 5, 300, 70, 1, "miles $"), P("g", "Crecimiento anual del flujo", -10, 15, 3, 0.5, "%"),
       P("n", "Vida del proyecto", 2, 20, 6, 1, "a\u00f1os"), P("r", "Tasa de descuento (TREMA)", 1, 30, 12, 0.5, "%")),
  function(p) { Fl <- p$F1 * (1 + p$g / 100)^(0:(p$n - 1)); vpn <- function(r) -p$I0 + sum(Fl / (1 + r)^(1:p$n)); rs <- seq(0, 0.6, length.out = 300)
    irr <- tryCatch(uniroot(vpn, c(-0.99, 5))$root, error = function(e) NA); pb <- which(cumsum(Fl) >= p$I0)[1]
    pl <- lines_plot(100 * rs, list("VPN (miles $)" = vapply(rs, vpn, 0)), xt = "tasa de descuento (%)", yt = "miles $") |> plotly::add_markers(x = p$r, y = vpn(p$r / 100), name = "Tu TREMA", marker = list(color = SA, size = 11))
    list(plot = pl, stats = c(paste0("VPN a ", p$r, " %: ", sfmt(vpn(p$r / 100)), " miles $ \u2192 ", if (vpn(p$r / 100) > 0) "se acepta" else "se rechaza"),
                              paste0("TIR: ", if (is.na(irr)) "no existe" else paste0(sfmt(100 * irr), " %")), paste0("Periodo de recuperaci\u00f3n simple: ", if (is.na(pb)) "no se recupera" else paste(pb, "a\u00f1os")),
                              paste0("Suma de flujos sin descontar: ", sfmt(sum(Fl)), " miles $"))) },
  c("La TIR es la tasa donde la curva cruza cero.", "Si la TREMA es menor que la TIR, el VPN es positivo.")),
SIM("market", "Oferta, demanda e impuesto", "Equilibrio de mercado con curvas lineales y el efecto de un impuesto por unidad.",
  list(P("a", "Demanda: precio m\u00e1ximo", 20, 200, 100, 1, "$"), P("b", "Pendiente de la demanda", 0.1, 5, 1, 0.1), P("c", "Oferta: precio m\u00ednimo", 0, 80, 10, 1, "$"),
       P("d", "Pendiente de la oferta", 0.1, 5, 1, 0.1), P("tax", "Impuesto por unidad", 0, 40, 0, 1, "$")),
  function(p) { Q <- seq(0, p$a / p$b, length.out = 200); Pd <- p$a - p$b * Q; Ps <- p$c + p$d * Q; q0 <- (p$a - p$c) / (p$b + p$d); qt <- (p$a - p$c - p$tax) / (p$b + p$d)
    pl <- lines_plot(Q, list("Demanda" = Pd, "Oferta" = Ps, "Oferta + impuesto" = Ps + p$tax), cols = c(SB, SD, SA), dash = c("solid", "solid", "dash"), xt = "cantidad", yt = "precio ($)")
    list(plot = pl, stats = c(paste0("Equilibrio sin impuesto: Q = ", sfmt(q0), ", P = ", sfmt(p$a - p$b * q0), " $"), paste0("Con impuesto: Q = ", sfmt(qt), "; paga el consumidor ", sfmt(p$a - p$b * qt), " $, recibe el productor ", sfmt(p$c + p$d * qt), " $"),
                              paste0("Recaudaci\u00f3n: ", sfmt(p$tax * qt), " $"), paste0("P\u00e9rdida irrecuperable: ", sfmt(0.5 * p$tax * (q0 - qt)), " $"),
                              paste0("Parte del impuesto que paga el consumidor: ", sfmt(100 * p$d / (p$b + p$d), 2), " %"))) },
  c("El lado m\u00e1s inel\u00e1stico del mercado (pendiente mayor) soporta m\u00e1s impuesto.", "El tri\u00e1ngulo entre las curvas es la p\u00e9rdida de eficiencia.")),
SIM("taylor", "Series de Taylor", "Polinomio de Taylor alrededor de x = 0 frente a la funci\u00f3n original.",
  list(P("fn", "Funci\u00f3n: 1 sen, 2 cos, 3 exp, 4 ln(1+x)", 1, 4, 1, 1), P("N", "Grado del polinomio", 0, 15, 3, 1), P("X", "Ventana \u00b1x", 1, 8, 4, 0.5)),
  function(p) { x <- seq(-p$X, p$X, length.out = 400); k <- 0:p$N; fn <- round(p$fn)
    c0 <- switch(fn, ifelse(k %% 2 == 1, (-1)^((k - 1) / 2) / factorial(k), 0), ifelse(k %% 2 == 0, (-1)^(k / 2) / factorial(k), 0), 1 / factorial(k), ifelse(k == 0, 0, (-1)^(k + 1) / pmax(k, 1)))
    f <- switch(fn, sin(x), cos(x), exp(x), ifelse(x > -1, log1p(pmax(x, -0.999)), NA)); T <- vapply(x, function(xx) sum(c0 * xx^k), 0)
    nm <- c("sen x", "cos x", "e^x", "ln(1+x)")[fn]; ok <- abs(f - T) < 0.01 & !is.na(f)
    list(plot = lines_plot(x, list(nm = f, "Taylor" = pmax(pmin(T, 1e3), -1e3)) |> setNames(c(nm, paste("Taylor grado", p$N))), cols = c(SD, SB), dash = c("solid", "dash"), xt = "x", yt = "y") |> plotly::layout(yaxis = list(range = c(-3, 3) * if (fn == 3) 10 else 1)),
         stats = c(paste0("Funci\u00f3n: ", nm, "; t\u00e9rminos no nulos: ", sum(c0 != 0)), paste0("Error en x = 1: ", formatC(abs(switch(fn, sin(1), cos(1), exp(1), log(2)) - sum(c0)), format = "e", digits = 2)),
                   paste0("Zona con error < 0.01: ", if (any(ok)) paste(sfmt(min(x[ok])), "a", sfmt(max(x[ok]))) else "ninguna"), if (fn == 4) "ln(1+x) solo converge para \u22121 < x \u2264 1" else "La serie converge para toda x")) },
  c("M\u00e1s t\u00e9rminos ensanchan la zona donde el polinomio sigue a la funci\u00f3n.", "Fuera del radio de convergencia, agregar t\u00e9rminos empeora la aproximaci\u00f3n.")),
SIM("integ", "Integraci\u00f3n num\u00e9rica", "Suma de Riemann (punto medio), trapecio y Simpson para \u222b sen(x) + x/2 dx en [0, b].",
  list(P("n", "Subintervalos n (par)", 2, 40, 4, 2), P("b", "L\u00edmite superior b", 1, 6, 3, 0.1)),
  function(p) { f <- function(x) sin(x) + x / 2; n <- 2 * round(p$n / 2); x <- seq(0, p$b, length.out = n + 1); h <- p$b / n; ex <- 1 - cos(p$b) + p$b^2 / 4
    mid <- h * sum(f(x[-1] - h / 2)); tra <- h * (sum(f(x)) - (f(x[1]) + f(x[n + 1])) / 2); sim <- h / 3 * (f(x[1]) + f(x[n + 1]) + 4 * sum(f(x[seq(2, n, 2)])) + 2 * sum(f(x[seq(3, n - 1, 2)])))
    xx <- seq(0, p$b, length.out = 300)
    pl <- sl(plotly::add_lines(plotly::add_trace(plotly::plot_ly(), x = x, y = f(x), type = "scatter", mode = "lines+markers", fill = "tozeroy", fillcolor = "rgba(127,162,247,0.25)", name = "Trapecios", line = list(color = SL)),
                               x = xx, y = f(xx), name = "f(x)", line = list(color = SD, width = 2.6)), "x", "f(x)")
    e <- function(v) formatC(abs(v - ex), format = "e", digits = 2)
    list(plot = pl, stats = c(paste0("Valor exacto: ", sfmt(ex, 6)), paste0("Punto medio: ", sfmt(mid, 6), " (error ", e(mid), ")"), paste0("Trapecio: ", sfmt(tra, 6), " (error ", e(tra), ")"), paste0("Simpson: ", sfmt(sim, 6), " (error ", e(sim), ")"))) },
  c("Duplicar n reduce el error del trapecio unas 4 veces y el de Simpson unas 16.", "El \u00e1rea sombreada es la aproximaci\u00f3n por trapecios.")),
SIM("surface", "Funciones de dos variables", "Curvas de nivel de f(x, y) = a\u00b7x\u00b2 + b\u00b7y\u00b2 + c\u00b7xy y su punto cr\u00edtico en el origen (criterio del hessiano).",
  list(P("a", "a", -3, 3, 1, 0.1), P("b", "b", -3, 3, 1, 0.1), P("c", "c (t\u00e9rmino cruzado)", -4, 4, 0.5, 0.1)),
  function(p) { g <- seq(-2, 2, length.out = 60); z <- outer(g, g, function(x, y) p$a * x^2 + p$b * y^2 + p$c * x * y); D <- 4 * p$a * p$b - p$c^2
    pl <- sl(plotly::add_contour(plotly::plot_ly(), x = g, y = g, z = t(z), colorscale = list(c(0, "#F1F3F6"), c(0.5, "#7FA2F7"), c(1, "#1E3A8A")), contours = list(showlabels = TRUE)), "x", "y")
    list(plot = pl, stats = c(paste0("Hessiano: [[2a, c], [c, 2b]]; determinante D = 4ab \u2212 c\u00b2 = ", sfmt(D)),
                              paste0("Origen: ", if (D > 0 && p$a > 0) "m\u00ednimo local" else if (D > 0 && p$a < 0) "m\u00e1ximo local" else if (D < 0) "punto silla" else "criterio no concluyente"),
                              "Gradiente \u2207f = (2ax + cy, 2by + cx); en el origen vale (0, 0)")) },
  c("Elipses = extremo; hip\u00e9rbolas = punto silla.", "El gradiente siempre es perpendicular a las curvas de nivel.")),
SIM("logic", "Tabla de verdad y mapa de Karnaugh", "Escribe los mint\u00e9rminos de una funci\u00f3n de 3 variables (A, B, C) como n\u00famero de 0 a 255 y obt\u00e9n su forma m\u00ednima.",
  list(P("code", "Funci\u00f3n (n\u00famero de 8 bits)", 0, 255, 150, 1)),
  function(p) { bits <- as.integer(intToBits(round(p$code))[1:8]); mins <- which(bits == 1) - 1
    best <- logic_min(mins); km <- matrix(bits[c(1, 2, 4, 3, 5, 6, 8, 7) ], 2, byrow = TRUE)
    pl <- sl(plotly::add_heatmap(plotly::plot_ly(), z = km, x = c("B'C'", "B'C", "BC", "BC'"), y = c("A'", "A"), colorscale = list(c(0, "#F1F3F6"), c(1, "#2563EB")), showscale = FALSE,
                                 text = km, texttemplate = "%{text}", textfont = list(size = 22, color = "#111827")), "BC (orden de Gray)", "A") |> plotly::layout(hovermode = "closest")
    list(plot = pl, stats = c(paste0("Mint\u00e9rminos: \u03a3m(", paste(mins, collapse = ", "), ")"), paste0("Forma m\u00ednima (suma de productos): F = ", best),
                              paste0("Compuertas aproximadas: ", if (best %in% c("0", "1")) 0 else length(strsplit(best, " + ", fixed = TRUE)[[1]]) + 1))) },
  c("En el mapa, las columnas siguen el c\u00f3digo Gray (00, 01, 11, 10): celdas vecinas difieren en una variable.", "Agrupar unos adyacentes en bloques de 2 o 4 elimina variables.")),
SIM("pwm", "Temporizador y PWM de un microcontrolador", "Frecuencia y resoluci\u00f3n de una se\u00f1al PWM a partir del reloj, el preescalador y el periodo del contador.",
  list(P("fclk", "Reloj del bus", 1, 48, 8, 1, "MHz"), P("pre", "Preescalador (potencia de 2)", 0, 7, 3, 1, "2^n"), P("per", "Periodo del contador", 10, 255, 200, 1, "cuentas"), P("duty", "Ciclo de trabajo", 0, 100, 30, 1, "%")),
  function(p) { fc <- p$fclk * 1e6 / 2^round(p$pre); fp <- fc / p$per; t <- seq(0, 3 / fp, length.out = 900); v <- ifelse((t * fp) %% 1 < p$duty / 100, 5, 0)
    list(plot = lines_plot(t * 1e3, list("Salida PWM (V)" = v, "Promedio" = rep(5 * p$duty / 100, length(t))), cols = c(SB, SA), dash = c("solid", "dash"), xt = "t (ms)", yt = "V") |> plotly::layout(yaxis = list(range = c(-0.5, 5.8))),
         stats = c(paste0("Reloj del contador: ", sfmt(fc / 1e3), " kHz"), paste0("Frecuencia PWM: ", sfmt(fp), " Hz (periodo ", sfmt(1e3 / fp), " ms)"),
                   paste0("Resoluci\u00f3n: ", sfmt(log2(p$per)), " bits (", p$per, " pasos de ", sfmt(100 / p$per), " %)"), paste0("Registro de comparaci\u00f3n: ", round(p$per * p$duty / 100), " cuentas"),
                   paste0("Voltaje promedio: ", sfmt(5 * p$duty / 100), " V"))) },
  c("Un periodo m\u00e1s largo da m\u00e1s resoluci\u00f3n pero menor frecuencia: hay que elegir.", "Para motores se busca PWM por encima de 20 kHz (inaudible).")),
SIM("subnet", "Subredes IPv4", "Divide una red /24 en subredes iguales y calcula m\u00e1scara, hosts y rangos.",
  list(P("o3", "Tercer octeto de 192.168.x.0", 0, 255, 10, 1), P("bits", "Bits prestados para subred", 0, 6, 2, 1)),
  function(p) { b <- round(p$bits); pre <- 24 + b; ns <- 2^b; size <- 2^(32 - pre); hosts <- size - 2; mask <- 256 - size
    starts <- (0:(ns - 1)) * size
    pl <- sl(plotly::add_bars(plotly::plot_ly(), x = paste0(".", starts), y = rep(hosts, ns), marker = list(color = SB), name = "Hosts \u00fatiles", text = paste0(".", starts + 1, " \u2013 .", starts + size - 2), textposition = "inside"), "subred (inicio)", "hosts")
    list(plot = pl, stats = c(paste0("Prefijo /", pre, "; m\u00e1scara 255.255.255.", mask), paste0(ns, " subredes de ", size, " direcciones (", hosts, " hosts \u00fatiles cada una)"),
                              paste0("Primera subred: 192.168.", p$o3, ".0/", pre, ", difusi\u00f3n 192.168.", p$o3, ".", size - 1), paste0("Hosts totales \u00fatiles: ", ns * hosts, " de 254 sin dividir"))) },
  c("Cada bit prestado duplica las subredes y reduce a la mitad sus hosts.", "Se pierden dos direcciones por subred: la de red y la de difusi\u00f3n.")),
SIM("fuzzy", "Controlador difuso de un ventilador", "Superficie de control de un sistema difuso tipo Mamdani: temperatura y humedad \u2192 velocidad del ventilador.",
  list(P("T", "Temperatura de prueba", 10, 40, 28, 0.5, "\u00b0C"), P("H", "Humedad de prueba", 0, 100, 60, 1, "%"), P("sh", "Anchura de los conjuntos", 0.5, 1.5, 1, 0.05)),
  function(p) { tri <- function(x, a, b, c) pmax(0, pmin((x - a) / (b - a), (c - x) / (c - b)))
    fz <- function(T, H) { w <- p$sh; tc <- c(tri(T, 0, 10, 22 * w + 3), tri(T, 15, 25, 35), tri(T, 28 / w, 40, 60)); hu <- c(tri(H, -1, 0, 60 * w), tri(H, 40 / w, 100, 101))
      r <- c(min(tc[1], hu[1]) * 10, min(tc[1], hu[2]) * 30, min(tc[2], hu[1]) * 45, min(tc[2], hu[2]) * 70, min(tc[3], hu[1]) * 85, min(tc[3], hu[2]) * 100)
      ws <- c(min(tc[1], hu[1]), min(tc[1], hu[2]), min(tc[2], hu[1]), min(tc[2], hu[2]), min(tc[3], hu[1]), min(tc[3], hu[2])); if (sum(ws) == 0) 0 else sum(r) / sum(ws) }
    Ts <- seq(10, 40, length.out = 40); Hs <- seq(0, 100, length.out = 40); z <- outer(Ts, Hs, Vectorize(fz))
    pl <- sl(plotly::add_heatmap(plotly::plot_ly(), x = Hs, y = Ts, z = z, colorscale = list(c(0, "#F1F3F6"), c(0.5, "#7FA2F7"), c(1, "#111827")), colorbar = list(title = "%")), "humedad (%)", "temperatura (\u00b0C)") |>
      plotly::add_markers(x = p$H, y = p$T, marker = list(color = SA, size = 12), name = "Punto de prueba") |> plotly::layout(hovermode = "closest")
    list(plot = pl, stats = c(paste0("Salida para T = ", p$T, " \u00b0C y H = ", p$H, " %: ", sfmt(fz(p$T, p$H)), " % de velocidad"), "6 reglas del tipo SI temperatura es X Y humedad es Y ENTONCES velocidad es Z",
                              "Desdifusi\u00f3n: promedio ponderado de las salidas de las reglas (centroide simplificado)")) },
  c("La superficie es suave: el control difuso interpola entre reglas en lugar de saltar.", "Mueve la anchura de los conjuntos y observa c\u00f3mo cambia la transici\u00f3n.")),
SIM("wind", "Energ\u00eda e\u00f3lica y solar", "Potencia de un aerogenerador contra la velocidad del viento (l\u00edmite de Betz) y curva I-V de una celda solar.",
  list(P("D", "Di\u00e1metro del rotor", 1, 120, 40, 1, "m"), P("Cp", "Coeficiente de potencia Cp", 0.1, 0.59, 0.42, 0.01), P("vr", "Velocidad nominal", 8, 16, 12, 0.5, "m/s"), P("G", "Irradiancia solar", 100, 1100, 1000, 10, "W/m\u00b2")),
  function(p) { rho <- 1.225; A <- pi * p$D^2 / 4; v <- seq(0, 25, length.out = 300); Pr <- 0.5 * rho * A * p$Cp * p$vr^3
    Pw <- ifelse(v < 3 | v > 25, 0, pmin(0.5 * rho * A * p$Cp * v^3, Pr)) / 1000
    V <- seq(0, 0.62, length.out = 200); Isc <- 3 * p$G / 1000; I <- pmax(Isc - 1e-9 * (exp(V / 0.0257 / 1.2) - 1), 0); Pm <- max(V * I)
    pl <- plotly::subplot(lines_plot(v, list("Aerogenerador (kW)" = Pw), xt = "viento (m/s)", yt = "kW"), lines_plot(V, list("Celda I (A)" = I, "Potencia (W)" = V * I), cols = c(SD, SA), xt = "V de la celda", yt = "A \u00b7 W"), nrows = 1, titleX = TRUE, titleY = TRUE)
    list(plot = pl, stats = c(paste0("\u00c1rea barrida: ", sfmt(A), " m\u00b2"), paste0("Potencia nominal: \u00bd\u03c1AC\u209av\u00b3 = ", sfmt(Pr / 1000), " kW"),
                              paste0("Betz: Cp m\u00e1x 16/27 = 0.593; tu Cp es el ", sfmt(100 * p$Cp / 0.593, 2), " % del l\u00edmite"), paste0("Celda: Isc = ", sfmt(Isc), " A; potencia m\u00e1xima ", sfmt(Pm), " W (FF \u2248 ", sfmt(Pm / (Isc * 0.6)), ")"))) },
  c("La potencia del viento crece con v\u00b3: el sitio importa m\u00e1s que la turbina.", "La celda entrega su m\u00e1xima potencia en la rodilla de la curva I-V (MPPT).")),
SIM("cut", "Maquinado: velocidad de corte y vida de herramienta", "rpm del husillo, tasa de remoci\u00f3n y vida de la herramienta con la ecuaci\u00f3n de Taylor V\u00b7T\u207f = C.",
  list(P("V", "Velocidad de corte", 20, 400, 150, 5, "m/min"), P("D", "Di\u00e1metro de la pieza", 5, 200, 50, 1, "mm"), P("f", "Avance", 0.05, 0.8, 0.25, 0.01, "mm/rev"), P("ap", "Profundidad de corte", 0.2, 6, 2, 0.1, "mm"),
       P("nt", "Exponente n (Taylor)", 0.1, 0.5, 0.25, 0.01)),
  function(p) { C <- 400; Vs <- seq(20, 400, length.out = 200); Tl <- (C / Vs)^(1 / p$nt); N <- 1000 * p$V / (pi * p$D); MRR <- p$V * 1000 * p$f * p$ap / 1000
    pl <- lines_plot(Vs, list("Vida de herramienta (min)" = Tl), xt = "V (m/min)", yt = "min") |> plotly::layout(yaxis = list(type = "log")) |> plotly::add_markers(x = p$V, y = (C / p$V)^(1 / p$nt), name = "Tu punto", marker = list(color = SA, size = 11))
    list(plot = pl, stats = c(paste0("Velocidad del husillo N = 1000V/(\u03c0D) = ", sfmt(N), " rpm"), paste0("Tasa de remoci\u00f3n: ", sfmt(MRR), " cm\u00b3/min"),
                              paste0("Vida de la herramienta (C = 400): ", sfmt((C / p$V)^(1 / p$nt)), " min"), paste0("Piezas por filo si cada corte dura 2 min: ", sfmt((C / p$V)^(1 / p$nt) / 2)))) },
  c("La vida cae muy r\u00e1pido al subir la velocidad: con n = 0.25, duplicar V divide la vida entre 16.", "Escala logar\u00edtmica en el eje vertical.")),
SIM("line", "Balanceo de una l\u00ednea de producci\u00f3n", "Tiempos de cinco estaciones frente al takt time: cuello de botella, eficiencia y producci\u00f3n por turno.",
  list(P("t1", "Estaci\u00f3n 1", 10, 90, 42, 1, "s"), P("t2", "Estaci\u00f3n 2", 10, 90, 55, 1, "s"), P("t3", "Estaci\u00f3n 3", 10, 90, 38, 1, "s"), P("t4", "Estaci\u00f3n 4", 10, 90, 61, 1, "s"),
       P("t5", "Estaci\u00f3n 5", 10, 90, 47, 1, "s"), P("dem", "Demanda por turno de 8 h", 100, 1200, 480, 10, "piezas")),
  function(p) { ts <- c(p$t1, p$t2, p$t3, p$t4, p$t5); takt <- 8 * 3600 / p$dem; cyc <- max(ts); eff <- sum(ts) / (length(ts) * cyc)
    pl <- sl(plotly::add_lines(plotly::add_bars(plotly::plot_ly(), x = paste("E", 1:5), y = ts, marker = list(color = ifelse(ts == cyc, SD, SB)), name = "Tiempo de estaci\u00f3n"),
                               x = paste("E", 1:5), y = rep(takt, 5), name = "Takt time", line = list(color = SA, width = 3, dash = "dash")), "estaci\u00f3n", "s")
    list(plot = pl, stats = c(paste0("Takt time = tiempo disponible/demanda = ", sfmt(takt), " s"), paste0("Cuello de botella: estaci\u00f3n ", which.max(ts), " (", cyc, " s)"),
                              paste0("Producci\u00f3n posible: ", floor(8 * 3600 / cyc), " piezas por turno ", if (cyc > takt) "(no alcanza la demanda)" else "(cumple)"),
                              paste0("Eficiencia de balanceo: ", sfmt(100 * eff, 3), " %"), paste0("Estaciones m\u00ednimas te\u00f3ricas: ", ceiling(sum(ts) / takt)))) },
  c("La l\u00ednea avanza al ritmo de su estaci\u00f3n m\u00e1s lenta.", "Barras por encima del takt time = la demanda no se cumple.")),
SIM("adc", "Puente de Wheatstone y convertidor A/D", "Galga extensom\u00e9trica en un cuarto de puente, amplificada y digitalizada: sensibilidad y resoluci\u00f3n.",
  list(P("Vex", "Excitaci\u00f3n del puente", 1, 10, 5, 0.5, "V"), P("GF", "Factor de galga", 1.5, 3, 2.1, 0.05), P("G", "Ganancia del amplificador", 1, 1000, 200, 1), P("bits", "Bits del ADC", 8, 16, 10, 1)),
  function(p) { eps <- seq(-2000, 2000, length.out = 300) * 1e-6; vo <- p$Vex * p$GF * eps / 4 / (1 + p$GF * eps / 2); va <- pmin(pmax(p$G * vo + 2.5, 0), 5)
    lsb <- 5 / 2^p$bits; code <- floor(va / lsb)
    list(plot = lines_plot(eps * 1e6, list("Salida amplificada (V)" = va, "Reconstrucci\u00f3n desde el ADC (V)" = code * lsb), cols = c(SB, SD), xt = "deformaci\u00f3n (\u00b5\u03b5)", yt = "V"),
         stats = c(paste0("Sensibilidad del puente: V\u2091\u2093\u00b7GF/4 = ", sfmt(p$Vex * p$GF / 4), " \u00b5V por \u00b5\u03b5"),
                   paste0("LSB del ADC: ", sfmt(lsb * 1e3), " mV"), paste0("Resoluci\u00f3n en deformaci\u00f3n: ", sfmt(lsb / (p$G * p$Vex * p$GF / 4) * 1e6), " \u00b5\u03b5"),
                   if (any(va >= 5 | va <= 0)) "La salida se satura: baja la ganancia" else "Sin saturaci\u00f3n en \u00b12000 \u00b5\u03b5")) },
  c("El puente convierte cambios de resistencia de 0.1 % en microvoltios; por eso se amplifica.", "M\u00e1s bits = escalones m\u00e1s finos en la reconstrucci\u00f3n.")),
SIM("conv", "Filtros de convoluci\u00f3n en una imagen", "Una imagen sint\u00e9tica filtrada con un kernel de 3\u00d73: suavizado, bordes (Sobel) o realce.",
  list(P("k", "Kernel: 1 promedio, 2 Sobel X, 3 Sobel Y, 4 laplaciano, 5 realce", 1, 5, 2, 1), P("noise", "Ruido", 0, 0.5, 0.1, 0.01), P("thr", "Umbral de binarizaci\u00f3n", 0, 1, 0, 0.05)),
  function(p) { set.seed(3); n <- 64; g <- expand.grid(x = 1:n, y = 1:n); img <- matrix(with(g, ((x - 22)^2 + (y - 30)^2 < 120) * 0.9 + (x > 38 & x < 58 & y > 10 & y < 50) * 0.6), n) + matrix(rnorm(n^2, 0, p$noise), n)
    K <- switch(round(p$k), matrix(1 / 9, 3, 3), matrix(c(-1, 0, 1, -2, 0, 2, -1, 0, 1), 3, byrow = TRUE), matrix(c(-1, -2, -1, 0, 0, 0, 1, 2, 1), 3, byrow = TRUE), matrix(c(0, 1, 0, 1, -4, 1, 0, 1, 0), 3, byrow = TRUE), matrix(c(0, -1, 0, -1, 5, -1, 0, -1, 0), 3, byrow = TRUE))
    out <- matrix(0, n, n); for (i in 2:(n - 1)) for (j in 2:(n - 1)) out[i, j] <- sum(img[(i - 1):(i + 1), (j - 1):(j + 1)] * K)
    if (round(p$k) %in% 2:4) out <- abs(out); if (p$thr > 0) out <- (out / max(out)) > p$thr
    cs <- list(c(0, "#0B1220"), c(1, "#EEF3FE"))
    pl <- plotly::subplot(sl(plotly::add_heatmap(plotly::plot_ly(), z = img, colorscale = cs, showscale = FALSE), "", ""), sl(plotly::add_heatmap(plotly::plot_ly(), z = out * 1, colorscale = cs, showscale = FALSE), "", ""), nrows = 1) |> plotly::layout(hovermode = "closest")
    list(plot = pl, stats = c(paste0("Kernel: ", c("promedio 3\u00d73", "Sobel horizontal", "Sobel vertical", "laplaciano", "realce")[round(p$k)]), paste0("Suma del kernel: ", sfmt(sum(K)), if (abs(sum(K)) < 1e-9) " (detecta cambios)" else " (conserva el brillo)"),
                              paste0("P\u00edxeles: ", n, "\u00d7", n, " = ", n^2, "; cada uno usa 9 multiplicaciones"))) },
  c("Izquierda: imagen original con ruido; derecha: imagen filtrada.", "Los kernels que suman cero responden solo donde la intensidad cambia: bordes.")),
SIM("arm", "Brazo rob\u00f3tico plano de 2 grados de libertad", "Cinem\u00e1tica directa e inversa de un brazo de dos eslabones y su espacio de trabajo.",
  list(P("L1", "Eslab\u00f3n 1", 10, 60, 40, 1, "cm"), P("L2", "Eslab\u00f3n 2", 10, 60, 30, 1, "cm"), P("q1", "\u00c1ngulo q1", -180, 180, 30, 1, "\u00b0"), P("q2", "\u00c1ngulo q2", -170, 170, 60, 1, "\u00b0")),
  function(p) { r <- p$q1 * pi / 180; s <- p$q2 * pi / 180; x1 <- p$L1 * cos(r); y1 <- p$L1 * sin(r); x2 <- x1 + p$L2 * cos(r + s); y2 <- y1 + p$L2 * sin(r + s)
    a <- seq(0, 2 * pi, length.out = 200); ro <- p$L1 + p$L2; ri <- abs(p$L1 - p$L2)
    pl <- sl(plotly::plot_ly() |> plotly::add_lines(x = ro * cos(a), y = ro * sin(a), name = "Alcance m\u00e1ximo", line = list(color = SG, dash = "dot")) |>
               plotly::add_lines(x = ri * cos(a), y = ri * sin(a), name = "Alcance m\u00ednimo", line = list(color = SG, dash = "dot")) |>
               plotly::add_trace(x = c(0, x1, x2), y = c(0, y1, y2), type = "scatter", mode = "lines+markers", name = "Brazo", line = list(color = SB, width = 6), marker = list(color = SD, size = 11)), "x (cm)", "y (cm)") |>
      plotly::layout(yaxis = list(scaleanchor = "x"), hovermode = "closest")
    c2 <- (x2^2 + y2^2 - p$L1^2 - p$L2^2) / (2 * p$L1 * p$L2)
    list(plot = pl, stats = c(paste0("Efector final: (", sfmt(x2), ", ", sfmt(y2), ") cm"), paste0("Espacio de trabajo: anillo entre ", sfmt(ri), " y ", sfmt(ro), " cm"),
                              paste0("Cinem\u00e1tica inversa: cos q2 = (x\u00b2 + y\u00b2 \u2212 L1\u00b2 \u2212 L2\u00b2)/(2L1L2) = ", sfmt(c2), " \u2192 dos soluciones: codo arriba y codo abajo"),
                              if (abs(sin(s)) < 0.05) "Cerca de una singularidad: el brazo est\u00e1 extendido o plegado" else paste0("Determinante del jacobiano L1L2 sen q2 = ", sfmt(p$L1 * p$L2 * sin(s))))) },
  c("La regi\u00f3n alcanzable es un anillo.", "Con q2 = 0 o 180\u00b0 el jacobiano se anula: el brazo pierde un grado de libertad.")),
SIM("regress", "Regresi\u00f3n lineal por m\u00ednimos cuadrados", "Ajuste de una recta a datos con ruido; coeficientes, R\u00b2 y residuos.",
  list(P("b1", "Pendiente real", -3, 3, 1.5, 0.1), P("noise", "Ruido", 0, 5, 1.5, 0.1), P("n", "Puntos", 5, 200, 30, 1), P("seed", "Semilla", 1, 50, 5, 1)),
  function(p) { set.seed(p$seed); x <- runif(p$n, 0, 10); y <- 2 + p$b1 * x + rnorm(p$n, 0, p$noise); m <- lm(y ~ x); xs <- c(0, 10)
    pl <- sl(plotly::add_lines(plotly::add_markers(plotly::plot_ly(), x = x, y = y, name = "Datos", marker = list(color = SL, size = 8)), x = xs, y = predict(m, data.frame(x = xs)), name = "Recta ajustada", line = list(color = SD, width = 3)), "x", "y") |> plotly::layout(hovermode = "closest")
    s <- summary(m)
    list(plot = pl, stats = c(paste0("y = ", sfmt(coef(m)[1]), " + ", sfmt(coef(m)[2]), " x (reales: 2 y ", p$b1, ")"), paste0("R\u00b2 = ", sfmt(s$r.squared)),
                              paste0("Error est\u00e1ndar de la pendiente: ", sfmt(s$coefficients[2, 2])), paste0("Valor p de la pendiente: ", formatC(s$coefficients[2, 4], format = "e", digits = 2)))) },
  c("La recta minimiza la suma de los cuadrados de las distancias verticales.", "M\u00e1s puntos estrechan la incertidumbre de la pendiente; m\u00e1s ruido baja R\u00b2.")),
SIM("sort", "Complejidad de algoritmos de ordenamiento", "Comparaciones de burbuja, inserci\u00f3n y mezcla (merge sort) contra el tama\u00f1o del arreglo.",
  list(P("N", "Tama\u00f1o m\u00e1ximo", 10, 2000, 500, 10), P("pre", "Arreglo ya ordenado (%)", 0, 100, 0, 5)),
  function(p) { n <- round(seq(10, p$N, length.out = 40)); o <- p$pre / 100
    bub <- n * (n - 1) / 2; ins <- (1 - o) * n * (n - 1) / 4 + n; mer <- n * log2(n)
    list(plot = lines_plot(n, list("Burbuja" = bub, "Inserci\u00f3n (promedio)" = ins, "Mezcla" = mer), xt = "n", yt = "comparaciones"),
         stats = c(paste0("n = ", p$N, ": burbuja ", sfmt(tail(bub, 1)), ", inserci\u00f3n ", sfmt(tail(ins, 1)), ", mezcla ", sfmt(tail(mer, 1))), paste0("Mezcla es ", sfmt(tail(bub, 1) / tail(mer, 1)), " veces m\u00e1s r\u00e1pido que burbuja"),
                   "O(n\u00b2) frente a O(n log n): la diferencia crece sin l\u00edmite")) },
  c("Inserci\u00f3n es casi lineal si el arreglo ya est\u00e1 ordenado.", "Para n grande, el algoritmo importa m\u00e1s que la computadora.")),
SIM("field", "Campo el\u00e9ctrico de dos cargas puntuales", "Potencial (curvas equipotenciales) de un dipolo o de dos cargas del mismo signo.",
  list(P("q1", "Carga q1", -5, 5, 2, 0.5, "nC"), P("q2", "Carga q2", -5, 5, -2, 0.5, "nC"), P("d", "Separaci\u00f3n", 0.5, 4, 2, 0.1, "m")),
  function(p) { g <- seq(-4, 4, length.out = 90); k <- 8.99; V <- outer(g, g, function(x, y) k * (p$q1 / sqrt((x + p$d / 2)^2 + y^2 + 0.02) + p$q2 / sqrt((x - p$d / 2)^2 + y^2 + 0.02)))
    V <- pmax(pmin(V, 60), -60)
    pl <- sl(plotly::add_contour(plotly::plot_ly(), x = g, y = g, z = t(V), colorscale = list(c(0, "#1E3A8A"), c(0.5, "#F1F3F6"), c(1, "#B45309")), ncontours = 30, colorbar = list(title = "V")), "x (m)", "y (m)") |>
      plotly::add_markers(x = c(-p$d / 2, p$d / 2), y = c(0, 0), marker = list(color = SD, size = 12), name = "Cargas") |> plotly::layout(hovermode = "closest", yaxis = list(scaleanchor = "x"))
    list(plot = pl, stats = c(paste0("Potencial en el punto medio: ", sfmt(k * (p$q1 + p$q2) / (p$d / 2)), " V"), paste0("Campo en el punto medio: ", sfmt(k * (p$q1 - p$q2) / (p$d / 2)^2), " V/m (hacia +x si es positivo)"),
                              paste0("Fuerza entre las cargas: ", sfmt(k * 1e-9 * p$q1 * p$q2 / p$d^2 * 1e9), " nN ", if (p$q1 * p$q2 < 0) "(atracci\u00f3n)" else "(repulsi\u00f3n)"))) },
  c("Las l\u00edneas de campo cruzan las equipotenciales en \u00e1ngulo recto.", "k = 8.99\u00d710\u2079 N\u00b7m\u00b2/C\u00b2; con cargas en nC el potencial queda en volts.")),
SIM("waves", "Superposici\u00f3n de ondas", "Suma de dos ondas viajeras: pulsaciones (frecuencias cercanas) u onda estacionaria (sentidos opuestos).",
  list(P("f1", "Frecuencia 1", 1, 10, 5, 0.1, "Hz"), P("f2", "Frecuencia 2", 1, 10, 5.5, 0.1, "Hz"), P("dir", "Sentido de la onda 2: 1 igual, \u22121 opuesto", -1, 1, 1, 2), P("t", "Instante t", 0, 2, 0, 0.02, "s")),
  function(p) { x <- seq(0, 4, length.out = 600); v <- 2; y1 <- sin(2 * pi * p$f1 * (p$t - x / v)); y2 <- sin(2 * pi * p$f2 * (p$t - p$dir * x / v))
    list(plot = lines_plot(x, list("Onda 1" = y1, "Onda 2" = y2, "Suma" = y1 + y2), cols = c(SG, SL, SB), dash = c("dot", "dot", "solid"), xt = "x (m)", yt = "y"),
         stats = c(paste0("Longitudes de onda: ", sfmt(v / p$f1), " y ", sfmt(v / p$f2), " m (v = 2 m/s)"), if (p$dir > 0) paste0("Frecuencia de pulsaci\u00f3n |f1 \u2212 f2| = ", sfmt(abs(p$f1 - p$f2)), " Hz") else "Sentidos opuestos: si f1 = f2 se forma una onda estacionaria con nodos fijos",
                   paste0("Amplitud m\u00e1xima de la suma: ", sfmt(max(abs(y1 + y2)))))) },
  c("Mueve el instante t para ver la onda avanzar.", "Con sentidos opuestos y la misma frecuencia, los nodos no se mueven.")),
SIM("stress", "Curva esfuerzo-deformaci\u00f3n", "Comportamiento el\u00e1stico-pl\u00e1stico de un material d\u00factil con endurecimiento (modelo de Ramberg\u2013Osgood simplificado).",
  list(P("E", "M\u00f3dulo de Young", 40, 220, 200, 1, "GPa"), P("Sy", "Esfuerzo de fluencia", 50, 900, 250, 5, "MPa"), P("Su", "Resistencia \u00faltima", 60, 1200, 400, 5, "MPa"), P("ef", "Deformaci\u00f3n a la fractura", 2, 50, 25, 1, "%")),
  function(p) { Su <- max(p$Su, p$Sy * 1.01); e <- seq(0, p$ef / 100, length.out = 400); ey <- p$Sy / (p$E * 1000)
    s <- ifelse(e <= ey, p$E * 1000 * e, p$Sy + (Su - p$Sy) * (1 - exp(-(e - ey) / (0.25 * p$ef / 100))))
    nk <- e > 0.85 * p$ef / 100; s[nk] <- s[nk] * (1 - 3 * (e[nk] - 0.85 * p$ef / 100))
    list(plot = lines_plot(100 * e, list("\u03c3 (MPa)" = s), xt = "deformaci\u00f3n (%)", yt = "MPa") |> plotly::add_markers(x = 100 * ey, y = p$Sy, name = "Fluencia", marker = list(color = SA, size = 11)),
         stats = c(paste0("Deformaci\u00f3n de fluencia: \u03c3y/E = ", sfmt(100 * ey), " %"), paste0("Resiliencia (\u00e1rea el\u00e1stica): ", sfmt(p$Sy^2 / (2 * p$E * 1000)), " MJ/m\u00b3"),
                   paste0("Tenacidad aprox. (\u00e1rea total): ", sfmt(sum(diff(e) * head(s, -1))), " MJ/m\u00b3"), paste0("Relaci\u00f3n de fluencia \u03c3y/\u03c3u = ", sfmt(p$Sy / Su)))) },
  c("La pendiente inicial es E; despu\u00e9s de la fluencia la deformaci\u00f3n es permanente.", "El \u00e1rea bajo la curva es la energ\u00eda que absorbe el material antes de romperse.")),
SIM("gas", "Gas ideal: isotermas y procesos", "Diagrama P-V de n moles de gas ideal; trabajo en un proceso isot\u00e9rmico entre dos vol\u00famenes.",
  list(P("n", "Moles n", 0.1, 5, 1, 0.1, "mol"), P("T", "Temperatura", 200, 800, 300, 5, "K"), P("V1", "Volumen inicial", 1, 50, 10, 0.5, "L"), P("V2", "Volumen final", 1, 50, 30, 0.5, "L")),
  function(p) { R <- 8.314; V <- seq(1, 50, length.out = 300); Ts <- c(p$T * 0.6, p$T, p$T * 1.4)
    ys <- lapply(Ts, function(T) p$n * R * T / (V / 1000) / 1000); names(ys) <- paste0("T = ", round(Ts), " K")
    W <- p$n * R * p$T * log(p$V2 / p$V1)
    list(plot = lines_plot(V, ys, cols = c(SL, SB, SD), xt = "V (L)", yt = "P (kPa)") |> plotly::layout(yaxis = list(range = c(0, max(ys[[3]][V >= 3])))),
         stats = c(paste0("Presi\u00f3n inicial: nRT/V = ", sfmt(p$n * R * p$T / (p$V1 / 1000) / 1000), " kPa"), paste0("Trabajo isot\u00e9rmico W = nRT ln(V2/V1) = ", sfmt(W), " J ", if (W > 0) "(lo hace el gas)" else "(se hace sobre el gas)"),
                   paste0("Calor intercambiado: Q = W = ", sfmt(W), " J (\u0394U = 0)"), paste0("Volumen molar a esta T y 1 atm: ", sfmt(R * p$T / 101.325), " L/mol")))  },
  c("Cada curva es una isoterma: PV constante.", "En un proceso isot\u00e9rmico todo el calor que entra sale como trabajo."))
)
names(SIMS) <- vapply(SIMS, function(s) s$id, "")

# minimal sum of products for 3 variables (Quine-McCluskey on a tiny scale, by brute force over implicants)
logic_min <- function(mins) {
  if (!length(mins)) return("0"); if (length(mins) == 8) return("1")
  terms <- expand.grid(A = c(0, 1, NA), B = c(0, 1, NA), C = c(0, 1, NA)); covers <- function(r) { m <- 0:7; bits <- cbind(m %/% 4, (m %/% 2) %% 2, m %% 2)
    m[apply(bits, 1, function(b) all(is.na(r) | b == r))] }
  imp <- list(); for (i in seq_len(nrow(terms))) { r <- unlist(terms[i, ]); cv <- covers(r); if (length(cv) && all(cv %in% mins)) imp[[length(imp) + 1]] <- list(r = r, cv = cv) }
  best <- NULL; bc <- Inf
  for (k in 1:4) { cmb <- utils::combn(length(imp), k, simplify = FALSE)
    for (cb in cmb) if (all(mins %in% unlist(lapply(imp[cb], `[[`, "cv")))) { cost <- sum(vapply(imp[cb], function(x) sum(!is.na(x$r)), 0)); if (cost < bc) { bc <- cost; best <- imp[cb] } }
    if (!is.null(best)) break }
  lit <- function(r) { s <- paste0(c("A", "B", "C")[!is.na(r)], ifelse(r[!is.na(r)] == 0, "'", "")); if (!length(s)) "1" else paste(s, collapse = "") }
  paste(vapply(best, function(x) lit(x$r), ""), collapse = " + ")
}

sim_ui <- function(s, inst) {
  S <- SIMS[[s$id]]; if (is.null(S)) return(tags$div(class = "tip-box", "Simulador no encontrado: ", s$id))
  ns <- function(x) paste0("sim_", inst, "_", x)
  tags$div(class = "sim-card",
    tags$div(class = "sim-h", icon("sliders-h"), " ", s$title %||% S$title), tags$p(class = "muted", HTML(md_inline(s$desc %||% S$desc))),
    tags$div(class = "sim-grid",
      tags$div(class = "sim-ctl", lapply(S$params, function(q) { v <- s$values[[q$id]] %||% q$value
        sliderInput(ns(q$id), paste0(q$label, if (nzchar(q$unit)) paste0(" (", q$unit, ")") else ""), min = q$min, max = q$max, value = v, step = q$step, width = "100%") })),
      tags$div(class = "sim-plot", plotly::plotlyOutput(ns("plot"), height = s$height %||% "420px"))),
    tags$div(class = "hc-panel", tags$div(class = "hc-col", tags$div(class = "hc-ph", icon("calculator"), " Calculado por la app"), uiOutput(ns("stats"))),
             tags$div(class = "hc-col", tags$div(class = "hc-ph", icon("book-reader"), " C\u00f3mo leerlo"), lapply(c(unlist(s$notes), S$notes), function(n) tags$div(class = "hc-li muted", HTML(md_inline(n)))))))
}
sim_server <- function(s, inst, input, output) {
  S <- SIMS[[s$id]]; if (is.null(S)) return(invisible())
  ns <- function(x) paste0("sim_", inst, "_", x)
  res <- reactive({ p <- lapply(S$params, function(q) input[[ns(q$id)]] %||% (s$values[[q$id]] %||% q$value)); names(p) <- vapply(S$params, `[[`, "", "id")
    tryCatch(S$f(p), error = function(e) list(plot = NULL, stats = paste("No se pudo calcular:", conditionMessage(e)))) })
  output[[ns("plot")]] <- plotly::renderPlotly({ r <- res(); req(r$plot); r$plot })
  output[[ns("stats")]] <- renderUI(tagList(lapply(Filter(Negate(is.null), as.list(res()$stats)), function(x) tags$div(class = "hc-li", x))))
}
