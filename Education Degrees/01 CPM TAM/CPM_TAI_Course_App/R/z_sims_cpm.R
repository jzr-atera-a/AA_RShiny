# R/z_sims_cpm.R - simuladores propios de la carrera Técnico en Automatización Industrial (CPM).
# Se agregan a SIMS (R/sims.R). Todos son ilustrativos: modelos ideales con fórmulas de libro, no mediciones.

step_plot <- function(x, ys, cols = c(SB, SD, SL, SG, SA), xt = "", yt = "", offset = 0) {
  p <- plotly::plot_ly()
  for (k in seq_along(ys)) p <- plotly::add_lines(p, x = x, y = ys[[k]] + offset * (length(ys) - k), name = names(ys)[k],
                                                  line = list(color = cols[(k - 1) %% length(cols) + 1], width = 2.4, shape = "hv"))
  sl(p, xt, yt)
}
bits_of <- function(v, n) as.integer(intToBits(as.integer(v))[n:1])

CPM_SIMS <- list(
SIM("divisor", "Ley de Ohm y divisor de voltaje", "Dos resistencias en serie con una carga en paralelo con R2: voltaje de salida, corrientes y potencias.",
  list(P("V", "Fuente V", 1, 30, 12, 0.5, "V"), P("R1", "R1", 0.1, 100, 20, 0.1, "k\u03a9"), P("R2", "R2", 0.1, 100, 10, 0.1, "k\u03a9"), P("RL", "Carga R_L", 0.1, 1000, 1000, 0.1, "k\u03a9")),
  function(p) { rp <- function(a, b) a * b / (a + b); Req <- rp(p$R2, p$RL); vo <- p$V * Req / (p$R1 + Req); vid <- p$V * p$R2 / (p$R1 + p$R2)
    rl <- 10^seq(-1, 3, length.out = 200); vrl <- p$V * rp(p$R2, rl) / (p$R1 + rp(p$R2, rl)); I <- p$V / (p$R1 + Req)
    pl <- plotly::add_markers(lines_plot(rl, list("V_o con carga" = vrl, "V_o sin carga" = rep(vid, length(rl))), cols = c(SB, SG), dash = c("solid", "dash"), xt = "R_L (k\u03a9)", yt = "V_o (V)"),
                              x = p$RL, y = vo, name = "Punto actual", marker = list(color = SD, size = 10)) |> plotly::layout(xaxis = list(type = "log"))
    list(plot = pl, stats = c(paste0("Sin carga: V_o = V\u00b7R2/(R1+R2) = ", sfmt(vid), " V"), paste0("Con carga: R2 \u2016 R_L = ", sfmt(Req), " k\u03a9 \u2192 V_o = ", sfmt(vo), " V"),
      paste0("Corriente de la fuente: ", sfmt(I), " mA"), paste0("Potencia en R1: ", sfmt(I^2 * p$R1), " mW"), paste0("Error por carga: ", sfmt(100 * (vid - vo) / vid, 2), " %"))) },
  c("Mientras R_L sea mucho mayor que R2 (10 veces o m\u00e1s), el divisor casi no se carga.", "As\u00ed se lleva la bater\u00eda de 12 V al rango de 0\u20135 V del ADC del PIC.")),
SIM("pf", "Factor de potencia y su correcci\u00f3n", "Carga inductiva monof\u00e1sica: potencia activa, reactiva y aparente, y el capacitor que corrige el factor de potencia.",
  list(P("P", "Potencia activa", 0.1, 20, 5, 0.1, "kW"), P("fp", "Factor de potencia inicial", 0.5, 0.99, 0.75, 0.01), P("fpd", "Factor de potencia deseado", 0.8, 1, 0.95, 0.01), P("V", "Voltaje", 110, 480, 220, 1, "V")),
  function(p) { Q1 <- p$P * tan(acos(p$fp)); Q2 <- p$P * tan(acos(p$fpd)); Qc <- max(0, Q1 - Q2); w <- 2 * pi * 60; C <- Qc * 1e3 / (w * p$V^2) * 1e6
    S1 <- p$P / p$fp; S2 <- p$P / p$fpd
    pl <- sl(plotly::add_trace(plotly::add_trace(plotly::plot_ly(), type = "scatter", mode = "lines+markers", x = c(0, p$P, p$P, 0), y = c(0, 0, Q1, 0), name = "Antes", line = list(color = SG, width = 3)),
              type = "scatter", mode = "lines+markers", x = c(0, p$P, p$P, 0), y = c(0, 0, Q2, 0), name = "Despu\u00e9s", line = list(color = SB, width = 3)), "P (kW)", "Q (kVAR)") |> plotly::layout(hovermode = "closest")
    list(plot = pl, stats = c(paste0("Antes: S = ", sfmt(S1), " kVA, Q = ", sfmt(Q1), " kVAR, I = ", sfmt(S1 * 1e3 / p$V), " A"), paste0("Despu\u00e9s: S = ", sfmt(S2), " kVA, I = ", sfmt(S2 * 1e3 / p$V), " A"),
      paste0("Reactiva que debe dar el capacitor: Q_C = ", sfmt(Qc), " kVAR"), paste0("Capacitor a 60 Hz: C = Q_C/(\u03c9V\u00b2) = ", sfmt(C), " \u00b5F"), paste0("Corriente ahorrada: ", sfmt(100 * (1 - S2 / S1), 2), " %"))) },
  c("El tri\u00e1ngulo de potencias: P horizontal, Q vertical, S la hipotenusa.", "El capacitor aporta reactiva capacitiva que cancela parte de la inductiva del motor.")),
SIM("osc555", "Temporizador 555 astable", "Frecuencia y ciclo de trabajo del 555 con dos resistencias y un capacitor.",
  list(P("RA", "R_A", 0.1, 100, 1, 0.1, "k\u03a9"), P("RB", "R_B", 0.1, 100, 10, 0.1, "k\u03a9"), P("C", "C", 0.001, 100, 10, 0.001, "\u00b5F")),
  function(p) { tH <- 0.693 * (p$RA + p$RB) * 1e3 * p$C * 1e-6; tL <- 0.693 * p$RB * 1e3 * p$C * 1e-6; T <- tH + tL; f <- 1 / T
    t <- seq(0, 3 * T, length.out = 1500); ph <- t %% T; out <- ifelse(ph < tH, 5, 0); Vc <- 5
    tauc <- (p$RA + p$RB) * 1e3 * p$C * 1e-6; taud <- p$RB * 1e3 * p$C * 1e-6
    vc <- ifelse(ph < tH, Vc - (Vc - Vc / 3) * exp(-ph / tauc), (2 * Vc / 3) * exp(-(ph - tH) / taud))
    list(plot = lines_plot(t * 1e3, list("Salida (pin 3)" = out, "Capacitor" = vc), cols = c(SB, SD), xt = "t (ms)", yt = "V"),
         stats = c(paste0("t_alto = 0.693(R_A+R_B)C = ", sfmt(tH * 1e3), " ms"), paste0("t_bajo = 0.693 R_B C = ", sfmt(tL * 1e3), " ms"),
                   paste0("f = 1.44/((R_A+2R_B)C) = ", sfmt(f), " Hz"), paste0("Ciclo de trabajo = ", sfmt(100 * tH / T), " %"))) },
  c("El capacitor oscila entre 1/3 y 2/3 de Vcc: esos son los umbrales de los comparadores internos.", "Con R_B mucho mayor que R_A el ciclo de trabajo se acerca a 50 %.")),
SIM("phase", "Control de fase con TRIAC", "Carga resistiva en 127 V / 60 Hz: el TRIAC se dispara con un retardo \u03b1 en cada semiciclo.",
  list(P("alpha", "\u00c1ngulo de disparo \u03b1", 0, 180, 60, 1, "\u00b0"), P("Vrms", "Voltaje de l\u00ednea", 100, 240, 127, 1, "V"), P("R", "Carga", 10, 500, 100, 1, "\u03a9")),
  function(p) { Vm <- p$Vrms * sqrt(2); th <- seq(0, 4 * pi, length.out = 1200); v <- Vm * sin(th); a <- p$alpha * pi / 180
    vo <- ifelse((th %% pi) >= a, v, 0); vr <- p$Vrms * sqrt(1 - a / pi + sin(2 * a) / (2 * pi))
    list(plot = lines_plot(th * 180 / pi, list("L\u00ednea" = v, "Carga" = vo), cols = c(SG, SB), dash = c("dot", "solid"), xt = "\u00e1ngulo (\u00b0)", yt = "V"),
         stats = c(paste0("V_rms en la carga = ", sfmt(vr), " V"), paste0("Potencia = V\u00b2/R = ", sfmt(vr^2 / p$R), " W (", sfmt(100 * vr^2 / p$Vrms^2, 2), " % de la plena)"),
                   paste0("Retardo de disparo: ", sfmt(p$alpha / 360 / 60 * 1e3), " ms despu\u00e9s del cruce por cero"))) },
  c("A mayor \u03b1, menos porci\u00f3n de cada semiciclo llega a la carga.", "Es el principio de los atenuadores de luz y los controles de velocidad de taladros.")),
SIM("adder", "Sumador binario de 4 bits", "Suma (o resta en complemento a 2) de dos n\u00fameros de 4 bits con acarreos y banderas.",
  list(P("A", "A", 0, 15, 9, 1), P("B", "B", 0, 15, 5, 1), P("sub", "Operaci\u00f3n (0 = suma, 1 = resta)", 0, 1, 0, 1)),
  function(p) { A <- round(p$A); B <- round(p$B); s <- round(p$sub); Bx <- if (s == 1) bitwAnd(bitwNot(B), 15) else B
    c <- s; S <- integer(4); Cs <- integer(5); Cs[1] <- c
    for (i in 1:4) { a <- bitwAnd(bitwShiftR(A, i - 1), 1); b <- bitwAnd(bitwShiftR(Bx, i - 1), 1); S[i] <- bitwXor(bitwXor(a, b), c); c <- bitwOr(bitwAnd(a, b), bitwAnd(c, bitwXor(a, b))); Cs[i + 1] <- c }
    r <- sum(S * 2^(0:3)); sg <- function(x) if (x > 7) x - 16 else x
    ov <- (sg(A) >= 0) == (sg(if (s) -sg(B) else B) >= 0) && (sg(r) >= 0) != (sg(A) >= 0)
    z <- rbind(rev(bits_of(A, 4)), rev(bits_of(Bx, 4)), Cs[1:4], S)[, 4:1]
    pl <- sl(plotly::add_heatmap(plotly::plot_ly(), z = z, x = c("b3", "b2", "b1", "b0"), y = c("A", if (s) "B' (invertido)" else "B", "Acarreo de entrada", "Suma"), showscale = FALSE,
                                 colorscale = list(c(0, "#F4F7FC"), c(1, SB)), text = z, texttemplate = "%{text}", textfont = list(size = 20, color = SD)), "bit", "") |> plotly::layout(hovermode = "closest", yaxis = list(autorange = "reversed"))
    list(plot = pl, stats = c(paste0(if (s) "A \u2212 B = A + B' + 1: " else "A + B: ", paste(rev(S), collapse = ""), "\u2082 = ", r, " (sin signo), ", sg(r), " (complemento a 2)"),
      paste0("Acarreo final C4 = ", Cs[5], if (s) " (en resta, C4 = 1 significa que no hubo pr\u00e9stamo)" else ""), paste0("Desbordamiento con signo: ", if (ov) "S\u00cd" else "no"),
      paste0("Cero (Z): ", as.integer(r == 0)))) },
  c("Cada columna es un sumador completo: S = a \u2295 b \u2295 c y C = ab + c(a \u2295 b).", "Para restar se invierten los bits de B y se mete un 1 en el acarreo de entrada.")),
SIM("counter", "Contador binario y divisor de frecuencia", "Un contador de 4 bits con reloj; cada flip-flop divide la frecuencia entre 2. Se puede truncar el m\u00f3dulo.",
  list(P("mod", "M\u00f3dulo del contador", 2, 16, 10, 1), P("fclk", "Frecuencia del reloj", 1, 1000, 100, 1, "Hz")),
  function(p) { m <- round(p$mod); n <- 2 * m + 2; k <- 0:(n * 2 - 1); q <- (k %/% 2) %% m; clk <- k %% 2
    t <- k / (2 * p$fclk) * 1e3
    ys <- list(CLK = clk, Q0 = bitwAnd(q, 1), Q1 = bitwAnd(bitwShiftR(q, 1), 1), Q2 = bitwAnd(bitwShiftR(q, 2), 1), Q3 = bitwAnd(bitwShiftR(q, 3), 1))
    list(plot = step_plot(t, ys, cols = c(SG, SB, SL, SD, SA), xt = "t (ms)", yt = "se\u00f1ales (desplazadas)", offset = 1.5) |> plotly::layout(yaxis = list(showticklabels = FALSE)),
         stats = c(paste0("Cuenta de 0 a ", m - 1, " y regresa a 0: m\u00f3dulo ", m), paste0("Frecuencia del \u00faltimo estado (salida \u00f7", m, "): ", sfmt(p$fclk / m), " Hz"),
                   paste0("Flip-flops necesarios: \u2308log\u2082 ", m, "\u2309 = ", ceiling(log2(m))), if (m == 10) "M\u00f3dulo 10: contador de d\u00e9cadas como el 7490" else NULL)) },
  c("Q0 cambia en cada flanco de reloj, Q1 cada dos, Q2 cada cuatro: cada etapa divide entre 2.", "Para un m\u00f3dulo que no es potencia de 2 se reinicia el contador al llegar al valor M.")),
SIM("flags", "ALU del Z80: suma de 8 bits y banderas", "Suma o resta dos bytes como lo hace el Z80 (ADD/SUB) y calcula S, Z, H, P/V, N y C.",
  list(P("A", "Registro A", 0, 255, 120, 1), P("B", "Operando", 0, 255, 10, 1), P("op", "Instrucci\u00f3n (0 = ADD A,B; 1 = SUB B)", 0, 1, 0, 1)),
  function(p) { A <- round(p$A); B <- round(p$B); sub <- round(p$op) == 1
    r <- if (sub) A - B else A + B; R <- r %% 256; sg <- function(x) if (x > 127) x - 256 else x
    S <- as.integer(R > 127); Z <- as.integer(R == 0); H <- as.integer(if (sub) (A %% 16) < (B %% 16) else (A %% 16 + B %% 16) > 15)
    V <- as.integer(if (sub) (sg(A) - sg(B)) > 127 || (sg(A) - sg(B)) < -128 else (sg(A) + sg(B)) > 127 || (sg(A) + sg(B)) < -128)
    C <- as.integer(r > 255 || r < 0); N <- as.integer(sub)
    fl <- c(S = S, Z = Z, H = H, "P/V" = V, N = N, C = C)
    pl <- sl(plotly::add_bars(plotly::plot_ly(), x = names(fl), y = as.numeric(fl), marker = list(color = ifelse(fl == 1, SB, "#CFE0F7")), text = as.character(fl), textposition = "outside", name = "Bandera"),
             "bandera", "valor") |> plotly::layout(yaxis = list(range = c(0, 1.3), dtick = 1), hovermode = "closest")
    list(plot = pl, stats = c(paste0(if (sub) "SUB B" else "ADD A,B", ": ", sprintf("%02Xh %s %02Xh = %02Xh", A, if (sub) "\u2212" else "+", B, R), " (", R, " sin signo, ", sg(R), " con signo)"),
      paste0("A = ", paste(bits_of(A, 8), collapse = ""), "  B = ", paste(bits_of(B, 8), collapse = ""), "  R = ", paste(bits_of(R, 8), collapse = "")),
      paste0("C = ", C, if (C) " (el resultado no cabe en 8 bits sin signo)" else "", " \u00b7 P/V = ", V, if (V) " (desbordamiento con signo)" else ""),
      paste0("H = ", H, " (acarreo del bit 3 al 4, lo usa DAA) \u00b7 Z = ", Z, " \u00b7 S = ", S))) },
  c("C se refiere a n\u00fameros sin signo; P/V (como desbordamiento), a n\u00fameros con signo.", "Prueba 7Fh + 01h: C = 0 pero V = 1, porque 127 + 1 no cabe en un byte con signo.")),
SIM("uart", "Trama UART y error de baudios", "Una trama serie con bit de inicio, datos (bit menos significativo primero), paridad y paro, y el error del divisor de baudios de un PIC16F877A.",
  list(P("ch", "Car\u00e1cter (c\u00f3digo ASCII)", 32, 126, 65, 1), P("baud", "Baudios (\u00edndice: 0=1200 1=2400 2=9600 3=19200 4=57600 5=115200)", 0, 5, 2, 1), P("fosc", "Oscilador del PIC", 1, 20, 4, 1, "MHz"), P("par", "Paridad (0 ninguna, 1 par)", 0, 1, 0, 1)),
  function(p) { B <- c(1200, 2400, 9600, 19200, 57600, 115200)[round(p$baud) + 1]; d <- rev(bits_of(p$ch, 8)); par <- if (round(p$par)) sum(d) %% 2 else NULL
    fr <- c(1, 1, 0, d, par, 1, 1); T <- 1 / B; t <- (seq_along(fr) - 1) * T * 1e3
    sp <- max(0, round(p$fosc * 1e6 / (16 * B) - 1)); Br <- p$fosc * 1e6 / (16 * (sp + 1)); e <- 100 * (Br - B) / B
    lab <- c("reposo", "reposo", "inicio", paste0("b", 0:7), if (!is.null(par)) "paridad", "paro", "reposo")
    pl <- step_plot(c(t, max(t) + T * 1e3), list(TX = c(fr, 1)), xt = "t (ms)", yt = "nivel l\u00f3gico") |>
      plotly::add_annotations(x = t + T * 500, y = 1.25, text = lab, showarrow = FALSE, font = list(size = 9, color = SD)) |> plotly::layout(yaxis = list(range = c(-0.2, 1.5)))
    list(plot = pl, stats = c(paste0("'", intToUtf8(round(p$ch)), "' = ", sprintf("%02Xh", round(p$ch)), " = ", paste(rev(d), collapse = ""), "\u2082 (se env\u00eda desde b0)"),
      paste0("Un bit dura 1/", B, " = ", sfmt(1e6 / B), " \u00b5s; la trama, ", 10 + length(par), " bits = ", sfmt((10 + length(par)) * 1e3 / B), " ms"),
      paste0("PIC a ", p$fosc, " MHz, BRGH = 1: SPBRG = ", sp, " \u2192 ", sfmt(Br, 6), " baudios"), paste0("Error = ", sfmt(e, 3), " % ", if (abs(e) <= 2) "(dentro de \u00b12 %: funciona)" else "(fuera de \u00b12 %: no es confiable)"))) },
  c("La tesis CPM encontr\u00f3 con este c\u00e1lculo que el PIC a 4 MHz no puede usar 115 200 baudios (+8.51 %) y fij\u00f3 su enlace en 9 600 (0.16 %).", "La f\u00f3rmula del divisor es la de la hoja de datos del PIC16F877A con BRGH = 1.")),
SIM("memtiming", "Tiempo de acceso a memoria y estados de espera", "\u00bfAlcanza el ciclo de lectura del Z80 para una memoria dada? Calcula el margen y los estados de espera necesarios.",
  list(P("f", "Reloj del Z80", 1, 10, 4, 0.5, "MHz"), P("tacc", "Tiempo de acceso de la memoria", 50, 600, 450, 10, "ns"), P("tdec", "Retardo del decodificador y buffers", 0, 80, 30, 1, "ns")),
  function(p) { T <- 1e3 / p$f; tdisp <- 2 * T - 40; need <- p$tacc + p$tdec; nw <- max(0, ceiling((need - tdisp) / T)); m0 <- tdisp - need; mw <- tdisp + nw * T - need
    fs <- seq(1, 10, by = 0.25); disp <- 2 * 1e3 / fs - 40
    pl <- plotly::add_markers(lines_plot(fs, list("Tiempo disponible sin esperas" = disp, "Tiempo que necesita la memoria" = rep(need, length(fs))), cols = c(SB, SA), dash = c("solid", "dash"), xt = "reloj (MHz)", yt = "ns"),
                              x = p$f, y = tdisp, name = "Punto actual", marker = list(color = SD, size = 10))
    list(plot = pl, stats = c(paste0("Periodo T = ", sfmt(T), " ns; disponible \u2248 ", sfmt(tdisp), " ns (modelo simplificado)"), paste0("Necesario: t_acc + t_dec = ", sfmt(need), " ns"),
      paste0("Margen sin esperas: ", sfmt(m0), " ns ", if (m0 >= 0) "(funciona)" else "(no alcanza)"), paste0("Estados de espera necesarios: ", nw, if (nw) paste0(" \u2192 margen ", sfmt(mw), " ns") else ""))) },
  c("El tiempo disponible se aproxima como 2 periodos menos 40 ns de retardos internos (\u2248 460 ns a 4 MHz, como en el tema): es un modelo did\u00e1ctico; en un dise\u00f1o real se usan las cifras de la hoja de datos.", "Donde la l\u00ednea azul cae bajo la naranja, la memoria necesita estados de espera o ser m\u00e1s r\u00e1pida.")),
SIM("dac", "Convertidor D/A y cuantizaci\u00f3n", "Un seno generado por un DAC de n bits: la salida es una escalera y el error de cuantizaci\u00f3n baja con m\u00e1s bits.",
  list(P("n", "Bits del DAC", 1, 12, 4, 1), P("Vref", "V_ref", 1, 10, 5, 0.1, "V"), P("N", "C\u00f3digo de prueba", 0, 4095, 169, 1)),
  function(p) { n <- round(p$n); L <- 2^n; t <- seq(0, 1, length.out = 800); x <- p$Vref / 2 * (1 + 0.95 * sin(2 * pi * t)); q <- floor(x / p$Vref * L) * p$Vref / L
    N <- min(round(p$N), L - 1)
    list(plot = lines_plot(t, list("Se\u00f1al deseada" = x, "Salida del DAC" = q, "Error \u00d710" = 10 * (x - q)), cols = c(SG, SB, SA), dash = c("dot", "solid", "solid"), xt = "ciclo", yt = "V"),
         stats = c(paste0("Niveles: 2^", n, " = ", L), paste0("LSB = V_ref/2^n = ", sfmt(p$Vref / L * 1e3), " mV"), paste0("Fondo de escala: ", sfmt(p$Vref * (L - 1) / L), " V"),
                   paste0("C\u00f3digo ", N, " \u2192 V_o = ", sfmt(p$Vref * N / L, 4), " V"), paste0("SNR ideal \u2248 6.02n + 1.76 = ", sfmt(6.02 * n + 1.76), " dB"))) },
  c("Con pocos bits la escalera es visible; con 10 o 12 bits casi se confunde con el seno.", "El error (naranja, amplificado 10 veces) nunca pasa de un LSB.")),
SIM("ultra", "Sensor ultras\u00f3nico: tiempo de vuelo", "Distancia a partir del eco de un HC-SR04, con la velocidad del sonido corregida por temperatura.",
  list(P("t", "Ancho del pulso de eco", 0.1, 25, 2.9, 0.1, "ms"), P("T", "Temperatura del aire", -10, 45, 20, 1, "\u00b0C")),
  function(p) { v <- 331.3 + 0.606 * p$T; d <- v * p$t / 1000 / 2; tt <- seq(0, 25, length.out = 200)
    pl <- plotly::add_markers(lines_plot(tt, list("A la temperatura elegida" = v * tt / 2000 * 100, "Suponiendo 20 \u00b0C" = 343.4 * tt / 2000 * 100), cols = c(SB, SG), dash = c("solid", "dash"), xt = "eco (ms)", yt = "distancia (cm)"),
                              x = p$t, y = d * 100, name = "Medici\u00f3n", marker = list(color = SD, size = 10))
    list(plot = pl, stats = c(paste0("v = 331.3 + 0.606\u00b7T = ", sfmt(v, 4), " m/s"), paste0("d = v\u00b7t/2 = ", sfmt(d * 100, 4), " cm"),
      paste0("Si se supone 20 \u00b0C: ", sfmt(343.4 * p$t / 20, 4), " cm (error ", sfmt(100 * (343.4 - v) / v, 2), " %)"), if (d > 4) "Fuera del alcance t\u00edpico del HC-SR04 (\u2248 4 m)" else if (d < 0.02) "Dentro de la zona ciega (< 2 cm)" else "Dentro del alcance del HC-SR04")) },
  c("Se divide entre 2 porque el sonido va y regresa.", "Para distancias de metros conviene compensar la temperatura.")),
SIM("segment", "Segmentaci\u00f3n del 8086", "La direcci\u00f3n f\u00edsica de 20 bits a partir de un segmento y un desplazamiento de 16 bits.",
  list(P("seg", "Registro de segmento", 0, 65535, 8192, 16), P("off", "Desplazamiento", 0, 65535, 336, 1)),
  function(p) { s <- round(p$seg); o <- round(p$off); pa <- (s * 16 + o) %% 2^20
    pl <- sl(plotly::add_bars(plotly::add_bars(plotly::plot_ly(), y = "Memoria (1 MB)", x = s * 16 / 1024, orientation = "h", name = "Antes del segmento", marker = list(color = "#E5EBF6")),
             y = "Memoria (1 MB)", x = 64, orientation = "h", name = "Segmento de 64 KB", marker = list(color = SB)) |>
             plotly::add_markers(x = pa / 1024, y = "Memoria (1 MB)", name = "Direcci\u00f3n f\u00edsica", marker = list(color = SD, size = 14, symbol = "diamond")), "KB", "") |>
      plotly::layout(barmode = "stack", xaxis = list(range = c(0, 1024)), hovermode = "closest")
    list(plot = pl, stats = c(sprintf("Segmento %04Xh \u00d7 10h = %05Xh", s, s * 16), sprintf("+ desplazamiento %04Xh", o), sprintf("= direcci\u00f3n f\u00edsica %05Xh (%s KB)", pa, sfmt(pa / 1024, 4)),
      sprintf("El segmento abarca %05Xh a %05Xh", s * 16, (s * 16 + 65535) %% 2^20), if (s * 16 + o >= 2^20) "La suma pasa de 1 MB: en el 8086 la direcci\u00f3n da la vuelta (A20)" else NULL)) },
  c("Muchos pares segmento:desplazamiento distintos apuntan a la misma direcci\u00f3n f\u00edsica.", "Los segmentos empiezan en m\u00faltiplos de 16 bytes (p\u00e1rrafos).")),
SIM("cache", "Memoria cach\u00e9 y pipeline", "Tiempo promedio de acceso con cach\u00e9 y ciclos de un pipeline de k etapas.",
  list(P("h", "Tasa de aciertos", 0.5, 1, 0.95, 0.01), P("tc", "Tiempo de la cach\u00e9", 1, 30, 10, 1, "ns"), P("tm", "Tiempo de la DRAM", 30, 200, 70, 1, "ns"), P("k", "Etapas del pipeline", 1, 20, 5, 1), P("n", "Instrucciones", 1, 100, 20, 1)),
  function(p) { hs <- seq(0.5, 1, by = 0.01); tav <- hs * p$tc + (1 - hs) * p$tm; t0 <- p$h * p$tc + (1 - p$h) * p$tm; k <- round(p$k); n <- round(p$n)
    pl <- plotly::add_markers(lines_plot(hs * 100, list("Tiempo promedio" = tav), xt = "tasa de aciertos (%)", yt = "ns"), x = p$h * 100, y = t0, name = "Punto actual", marker = list(color = SD, size = 10))
    list(plot = pl, stats = c(paste0("t = h\u00b7t_c + (1\u2212h)\u00b7t_m = ", sfmt(t0), " ns (", sfmt(p$tm / t0), " veces m\u00e1s r\u00e1pido que solo DRAM)"),
      paste0("Pipeline: ", n, " instrucciones en k + n \u2212 1 = ", k + n - 1, " ciclos (sin pipeline: ", k * n, ")"), paste0("Aceleraci\u00f3n = ", sfmt(k * n / (k + n - 1)), " (tiende a k = ", k, ")"))) },
  c("Cerca del 100 % de aciertos cada punto cuenta mucho.", "El pipeline ideal no cuenta burbujas por saltos ni dependencias.")),
SIM("ackermann", "Direcci\u00f3n Ackermann y diferencial", "\u00c1ngulos de las ruedas delanteras y velocidades de las traseras para un radio de giro, con la geometr\u00eda del generador de comandos de la tesis CPM.",
  list(P("rho", "Radio de giro \u03c1", 0.3, 5, 1, 0.05, "m"), P("L", "Distancia entre ejes \u2113", 0.2, 0.6, 0.34, 0.005, "m"), P("b", "V\u00eda b", 0.15, 0.5, 0.30, 0.005, "m"), P("lam", "Factor diferencial \u03bb", 0, 1, 0.5, 0.05)),
  function(p) { rmin <- 0.5; rs <- seq(0.3, 5, by = 0.02); rsat <- pmax(rs, rmin)
    di <- atan(p$L / (p$rho - p$b / 2)) * 180 / pi; de <- atan(p$L / (p$rho + p$b / 2)) * 180 / pi
    k <- 1 / max(p$rho, rmin); d <- atan(p$L * k) * 180 / pi; ve <- 1 + p$lam * p$b * k / 2; vi <- 1 - p$lam * p$b * k / 2
    pl <- plotly::add_markers(lines_plot(rs, list("\u03b4 bicicleta (saturado)" = atan(p$L / rsat) * 180 / pi, "\u03b4 interior" = atan(p$L / pmax(rs - p$b / 2, 0.01)) * 180 / pi, "\u03b4 exterior" = atan(p$L / (rs + p$b / 2)) * 180 / pi),
                              cols = c(SD, SB, SL), dash = c("solid", "dot", "dot"), xt = "\u03c1 (m)", yt = "\u03b4 (\u00b0)"), x = p$rho, y = d, name = "Punto actual", marker = list(color = SA, size = 10)) |> plotly::layout(yaxis = list(range = c(0, 70)))
    list(plot = pl, stats = c(paste0("Curvatura \u03ba = ", sfmt(k), " m\u207b\u00b9", if (p$rho < rmin) " (saturada a 2.0: radio m\u00ednimo 0.5 m)" else ""), paste0("\u00c1ngulo del modelo de bicicleta \u03b4 = atan(\u2113\u03ba) = ", sfmt(d), "\u00b0"),
      paste0("Rueda interior ", sfmt(di), "\u00b0 y exterior ", sfmt(de), "\u00b0"), paste0("Velocidades traseras: exterior \u00d7", sfmt(ve), ", interior \u00d7", sfmt(vi), " (\u03bb = ", p$lam, ")"))) },
  c("La tesis satura la curvatura en 2.0 m\u207b\u00b9 (\u03c1 m\u00ednimo de 0.50 m), que con \u2113 = 0.34 m da \u03b4 m\u00e1ximo de 34.2\u00b0.", "El diferencial es v(1 \u00b1 \u03bb b\u03ba/2) con \u03bb \u2208 {0.25, 0.5, 0.75} en la tesis. Valores ilustrativos: la constante del servo k_s se calibra en el veh\u00edculo."))
)
for (s in CPM_SIMS) SIMS[[s$id]] <- s
rm(s)
