#!/usr/bin/env python3
"""
Generador sintético y reproducible de SolarSur (Caso 16 - ABD).

Genera:
  - Inventario en 4 niveles (PLANTA -> INVERSOR -> STRING -> PANEL)
  - Relaciones dirigidas con anomalías controladas (huérfanos y ciclos)
  - Contratos PPA por planta
  - Partes históricos de avería con descripción y solución en español
  - Asignaciones iniciales usuario-planta para VPD (F7)
  - Conjuntos de evaluación independientes (calculados por BFS propio):
      * tests/averias.csv             (50 averías de aceptación CA1/CA2)
      * tests/preguntas.csv           (120 casos de evaluación IA)
      * tests/anomalias_esperadas.csv (10 anomalías sembradas para CA4)
      * datos/generados/partes_referencia.csv (etiquetas ciegas para F4)

Solo emplea biblioteca estándar de Python para garantizar reproducibilidad
entre ejecuciones.
"""

from __future__ import annotations

import argparse
import csv
import datetime as dt
import hashlib
import json
import pathlib
import random
from collections import defaultdict, deque


TAXONOMIA = {
    "PLANTA": [
        {
            "cat": "PLT_TRAFO",
            "solucion_resumen": "Aislar transformador elevador, verificar relé Buchholz y nivel/dieléctrico de aceite antes de reenergizar",
            "desc": [
                "Disparo del relé Buchholz en el transformador elevador de la planta con alarma de acumulación de gas y caída total de generación.",
                "Sobretemperatura en el devanado de media tensión del transformador principal ({val}°C), desconexión de cabecera y pérdida completa de vertido.",
                "Fuga localizada de aceite dieléctrico en la junta del radiador del transformador elevador con nivel bajo en el depósito de expansión.",
            ],
            "sol": [
                "Desenergizar y bloquear el transformador elevador, tomar muestra cromatográfica del aceite, purgar el relé Buchholz y sustituir juntas dañadas.",
                "Verificar aislamiento entre devanados, comprobar termómetro de aceite, reparar la pérdida en el radiador y reponer fluido dieléctrico.",
                "Aislar la celda de transformador, revisar gases disueltos y sistema de refrigeración forzada; rearmar protecciones solo tras ensayo OK.",
            ],
            "eval_paraphrase": [
                "Caída general de toda la instalación por alerta de gases en la cuba de aceite del trafo principal",
                "Parada total de la central tras calentarse en exceso los bobinados del elevador de media tensión",
                "Se ha perdido producción entera en la planta por descenso del fluido aislante en el transformador",
            ],
        },
        {
            "cat": "PLT_MEDIA_TENSION",
            "solucion_resumen": "Inspeccionar celdas de media tensión, fusibles/interruptor MT y verificar protecciones 50/51 antes de reconectar",
            "desc": [
                "Apertura automática del interruptor de media tensión en celda de línea por sobreintensidad instantánea (función 50) dejando la planta sin evacuar.",
                "Disparo de la protección 51N por defecto a tierra en la barra de media tensión de la central fotovoltaica ({val} A de fuga).",
                "Fallo en la bobina de cierre de la celda motorizada de MT; no permite reconexión tras hueco de tensión externo.",
            ],
            "sol": [
                "Inspeccionar visual y termográficamente las celdas de MT, medir aislamiento de cables subterráneos y comprobar el disparo de relés 50/51.",
                "Sustituir la bobina de accionamiento defectuosa, verificar seccionadores de puesta a tierra y confirmar continuidad del embarrado de MT.",
                "Localizar el tramo afectado en media tensión con megóhmetro, despejar la falta y realizar maniobra de reconexión coordinada con red.",
            ],
            "eval_paraphrase": [
                "El seccionador de salida en MT se abrió por corriente excesiva y ha desconectado la estación entera",
                "Salto de la protección homopolar por derivación a masa en la sala de celdas de media tensión",
                "Imposible volver a acoplar la instalación porque el mecanismo de cierre de la celda de MT no actúa",
            ],
        },
        {
            "cat": "PLT_SUBESTACION",
            "solucion_resumen": "Coordinar con operador de red, revisar relé de tensión/frecuencia (27/59/81) y registrar evento en osciloscopio",
            "desc": [
                "Desconexión total de la planta por actuación de la protección de subtensión en el punto de frontera con la subestación ({val} kV).",
                "Alarma de desacoplo por desviación de frecuencia de red fuera de banda (protección 81O/81U) durante perturbación en la línea de evacuación.",
                "Disparo por sobretensión sostenida en la subestación colectora tras descarga de carga en el nudo regional.",
            ],
            "sol": [
                "Descargar los registros oscilográficos del relé de interconexión, validar curvas 27/59/81 y coordinar permiso de reconexión con distribuidora.",
                "Comprobar transformadores de medida de tensión en frontera, revisar consignas de regulación Q(U) y restablecer la conexión gradualmente.",
                "Verificar ausencia de sobretensiones transitorias en barras, inspeccionar autoválvulas y confirmar estabilidad de red antes de sincronizar.",
            ],
            "eval_paraphrase": [
                "Corte de exportación en toda la estación por caída de voltaje fuera de margen en el punto de enlace",
                "La subestación externa nos ha desacoplado al salirse la frecuencia eléctrica de los límites permitidos",
                "Protecciones de sobrevoltaje han parado la central tras una maniobra en la red regional",
            ],
        },
        {
            "cat": "PLT_ALIM_AUX",
            "solucion_resumen": "Restaurar servicios auxiliares, revisar SAI/baterías de 110 Vcc y sustituir magnetotérmico de control",
            "desc": [
                "Pérdida de alimentación de servicios auxiliares en el centro de transformación; caen relés de protección, PLC y telecontrol de la planta.",
                "Descarga profunda del banco de baterías de 110 Vcc y fallo del rectificador-cargador, bloqueando el mando de los interruptores principales.",
                "Disparo del magnetotérmico general del cuadro de auxiliares tras tormenta eléctrica dejando sin tensión los equipos de medida.",
            ],
            "sol": [
                "Comprobar tensión de salida del transformador de servicios auxiliares, sustituir magnetotérmico averiado y verificar autonomía del SAI.",
                "Revisar puente rectificador del cargador de corriente continua, medir vasos de la batería de 110 Vcc y probar disparos de protección.",
                "Sustituir protectores contra sobretensiones transitorias del cuadro auxiliar y restablecer la supervisión SCADA de planta.",
            ],
            "eval_paraphrase": [
                "Nos hemos quedado a oscuras en el cuadro de control de la instalación sin alimentación para relés ni PLC",
                "El acumulador de respaldo de corriente continua se agotó y no deja accionar la aparamenta principal",
                "Sin tensión secundaria en los auxiliares de la caseta tras una descarga atmosférica",
            ],
        },
    ],
    "INVERSOR": [
        {
            "cat": "INV_VENTILACION",
            "solucion_resumen": "Limpiar filtros y disipadores, comprobar PWM y sustituir ventiladores dañados del inversor",
            "desc": [
                "Limitación de potencia (derating) y parada por sobretemperatura interna ({val}°C) en el inversor; ventilador principal bloqueado por polvo.",
                "Alarma térmica en la cámara de potencia del inversor con flujo de aire reducido y filtros de admisión completamente colmatados.",
                "Fallo del tacómetro de los extractores axiales del inversor que dispara la protección de temperatura en horas centrales.",
            ],
            "sol": [
                "Abrir el compartimento de refrigeración, soplar disipadores térmicos, sustituir filtros antipolvo y reemplazar ventilador con rodamientos gripados.",
                "Comprobar señal PWM del controlador de ventilación, verificar giro libre de extractores y validar curva térmica tras rearme.",
                "Limpiar rejillas de entrada y salida de aire, confirmar temperatura de IGBT estable por debajo del umbral nominal y cerrar parte.",
            ],
            "eval_paraphrase": [
                "El equipo convertidor baja carga y se desconecta al mediodía por exceso de calor con turbina parada",
                "Calentamiento excesivo dentro de la envolvente del inversor debido a filtros saturados de suciedad",
                "Salto de temperatura en el módulo de potencia porque los extractores no giran a las revoluciones debidas",
            ],
        },
        {
            "cat": "INV_IGBT",
            "solucion_resumen": "Comprobar cortocircuito en etapa de potencia, reemplazar módulo IGBT/driver y realizar ensayo en vacío",
            "desc": [
                "Disparo inmediato por fallo de hardware en el puente de potencia IGBT del inversor con código de sobrecorriente en fase AC.",
                "Daño en placa driver de disparo de los semiconductores de potencia; el inversor intenta arrancar y vuelve a error crítico.",
                "Cortocircuito detectado en el módulo de transistores del bus DC-AC con olor a componente quemado en la tarjeta de potencia.",
            ],
            "sol": [
                "Aislar DC y AC, descargar condensadores del bus, comprobar diodos y transistores con multímetro y sustituir el módulo IGBT averiado.",
                "Reemplazar tarjeta driver y pasta térmica del disipador respetando par de apriete; verificar pulsos de puerta antes de conectar red.",
                "Sustituir la etapa de potencia completa del inversor, actualizar firmware y ejecutar prueba escalonada de inyección al 25-50-100 %.",
            ],
            "eval_paraphrase": [
                "Avería grave en la electrónica de conmutación de potencia del convertidor con disparo por sobreintensidad",
                "La etapa de semiconductores presenta un corto y el equipo entra en fallo crítico al arrancar",
                "Tarjeta excitadora del puente inversor quemada impidiendo modular hacia alterna",
            ],
        },
        {
            "cat": "INV_PLL_RED",
            "solucion_resumen": "Revisar impedancia y tensión AC en bornas, ajustar parámetros de red/PLL y confirmar estabilidad de fase",
            "desc": [
                "Error recurrente de sincronismo con la red eléctrica (pérdida de lazo PLL) en el inversor durante rampas de irradiancia ({val} ms).",
                "Desconexiones intermitentes por asimetría de fases AC y diferencia de tensión superior al umbral entre el inversor y el trafo.",
                "Fallo de detección de isla activa (anti-islanding) que obliga al inversor a reiniciar el acoplamiento cada pocos minutos.",
            ],
            "sol": [
                "Medir tensiones entre fases y neutro en bornas AC, reapretar conexiones de salida y verificar ausencia de falsos contactos.",
                "Ajustar impedancia de red configurada y parámetros de ventana de fase del lazo PLL conforme a normativa de conexión.",
                "Analizar calidad de red con analizador de armónicos y comprobar que el filtro EMI de salida no presenta degradación.",
            ],
            "eval_paraphrase": [
                "El inversor pierde la referencia de fase con la compañía y se desconecta continuamente",
                "Cortes repetidos al no coincidir el ángulo y equilibrio trifásico en la salida hacia el cuadro",
                "Imposible mantener enganche estable en alterna por disparos continuos de sincronización",
            ],
        },
        {
            "cat": "INV_MPPT",
            "solucion_resumen": "Comprobar desequilibrio de entradas DC, actualizar firmware y recalibrar/sustituir módulo seguidor MPPT",
            "desc": [
                "Rendimiento anómalo en uno de los canales MPPT del inversor: tensión fija en circuito abierto y corriente nula pese a plena insolación.",
                "Oscilación continua del punto de máxima potencia en el seguidor DC provocando caídas del {val} % en la energía inyectada.",
                "Error de medición del sensor Hall de corriente en la entrada del MPPT 2 que desactiva la conversión del canal afectado.",
            ],
            "sol": [
                "Comparar tensión e intensidad de cada entrada DC con pinza amperimétrica, aislar el canal afectado y revisar fusibles internos.",
                "Calibrar los sensores de corriente del bloque MPPT, actualizar firmware de control y verificar seguimiento de irradiancia.",
                "Sustituir la placa reguladora DC-DC del MPPT dañado y confirmar convergencia de potencia con el resto de canales.",
            ],
            "eval_paraphrase": [
                "Uno de los seguidores solares del inversor se queda clavado sin extraer corriente con sol directo",
                "Pérdida notable de producción porque el rastreador de potencia del canal de continua oscila sin estabilizar",
                "Lectura falsa de amperaje en la entrada DC que bloquea parcialmente la conversión",
            ],
        },
        {
            "cat": "INV_FUGA_AC",
            "solucion_resumen": "Medir resistencia de aislamiento DC/AC, inspeccionar humedad/varistores y restablecer diferencial tipo B",
            "desc": [
                "Disparo del dispositivo de corriente residual (RCD) en la salida AC del inversor tras lluvia intensa, con alarma RISO baja ({val} kOhm).",
                "Fuga a tierra detectada en el arranque matinal del inversor por condensación interna en la caja de bornas.",
                "Corriente de fuga capacitiva elevada supera el umbral del diferencial impidiendo el cierre de los relés AC.",
            ],
            "sol": [
                "Comprobar resistencia de aislamiento de los circuitos AC y DC con megóhmetro a 1000 V, secar envolvente y sustituir juntas estancas.",
                "Revisar varistores de protección AC/DC y cables de tierra; reemplazar el componente que presenta derivación.",
                "Confirmar sensibilidad correcta del interruptor diferencial tipo B y realizar ciclo de arranque controlado tras comprobar RISO.",
            ],
            "eval_paraphrase": [
                "Salta el diferencial del convertidor en días húmedos con alerta de aislamiento insuficiente",
                "Derivación hacia tierra por agua condensada en el compartimento de conexión del inversor",
                "La protección residual no deja armar los contactores de alterna por corriente de escape elevada",
            ],
        },
        {
            "cat": "INV_SCADA",
            "solucion_resumen": "Revisar bus RS485/Ethernet, verificar resistencias terminadoras y reiniciar/sustituir tarjeta de comunicaciones",
            "desc": [
                "Pérdida total de telemetría Modbus TCP / RS485 del inversor en el sistema SCADA aunque el equipo continúa generando localmente.",
                "Errores CRC masivos en el lazo de comunicaciones del inversor con cortes intermitentes de supervisión y consignas de potencia.",
                "Tarjeta de comunicaciones Ethernet del inversor sin enlace físico (link down) tras actualización de switch de planta.",
            ],
            "sol": [
                "Verificar continuidad y apantallamiento del par trenzado RS485, comprobar polaridad A/B y resistencia terminadora de 120 ohmios.",
                "Sustituir cable RJ45 sulfatado, comprobar configuración IP/Modbus y reiniciar el módulo de comunicaciones del inversor.",
                "Actualizar firmware de la tarjeta logger y confirmar respuesta estable de registros desde el concentrador SCADA.",
            ],
            "eval_paraphrase": [
                "El equipo sigue produciendo pero desaparece de la monitorización remota y no recibe órdenes",
                "Fallos de enlace en el puerto de datos que impiden leer las métricas del convertidor desde sala",
                "Paquetes corruptos constantes en el bus de control de comunicaciones del inversor",
            ],
        },
    ],
    "STRING": [
        {
            "cat": "STR_MC4",
            "solucion_resumen": "Cortar tramo dañado, recrimpar conectores MC4 homologados del mismo fabricante y comprobar termografía",
            "desc": [
                "Sobrecalentamiento severo y plástico fundido en conector MC4 del string ({val}°C en cámara termográfica) con riesgo de arco eléctrico DC.",
                "Resistencia de contacto elevada en un par de conectores rápidos mal crimpados generando caída de tensión e intermitencias.",
                "Arco DC detectado en la unión de cableado del string por acoplamiento de conectores MC4 de marcas incompatibles.",
            ],
            "sol": [
                "Desconectar string en vacío, sanear cable hasta conductor limpio y crimpar pareja nueva de conectores MC4 homologados de la misma serie.",
                "Sustituir los terminales sulfatados con crimpadora calibrada, verificar estanqueidad y aplicar prueba de tracción mecánica.",
                "Rehacer la conexión, medir caída de tensión bajo carga y confirmar temperatura uniforme con inspección termográfica.",
            ],
            "eval_paraphrase": [
                "Terminales rápidos derretidos en el ramal por mal contacto con peligro de chispa en continua",
                "Punto muy caliente detectado en la clavija DC que une los módulos de la rama solar",
                "Unión solar deteriorada al mezclar enchufes de distintos fabricantes generando pérdidas térmicas",
            ],
        },
        {
            "cat": "STR_FUSIBLE",
            "solucion_resumen": "Descartar cortocircuito en el string, inspeccionar portafusibles gPV y sustituir fusible de amperaje nominal",
            "desc": [
                "Fusible gPV del polo positivo fundido en la caja combinadora; la corriente del string cayó a 0 A mientras el resto produce normal.",
                "Alarma de intensidad nula en string {val}: portafusibles recalentado con contacto ennegrecido por aflojamiento de borne.",
                "Disparo reiterado del cartucho fusible de 15 A del string durante pico de irradiancia de mediodía.",
            ],
            "sol": [
                "Aislar string y medir Voc e Isc para descartar cortocircuito o módulo dañado antes de reemplazar el fusible gPV.",
                "Sustituir portafusibles quemado y cartucho por recambio de idéntico calibre y curva gPV; reapretar bornas con llave dinamométrica.",
                "Comprobar corriente equilibrada del ramal frente a strings vecinos y confirmar ausencia de calentamiento en el seccionador DC.",
            ],
            "eval_paraphrase": [
                "Se ha abierto la protección por cartucho de continua en la caja de strings y la línea no aporta amperios",
                "El portafusible presenta quemaduras por borne flojo dejando muerta la cadena completa",
                "Rotura repetida del elemento fusible de protección solar al subir la radiación",
            ],
        },
        {
            "cat": "STR_CABLE_ROEDOR",
            "solucion_resumen": "Aislar circuito DC, sustituir tramo solar mordido/seccionado y proteger canalización con tubo corrugado",
            "desc": [
                "Cable solar de {val} mm² parcialmente seccionado con mordeduras de roedor bajo la estructura, provocando pérdida intermitente de generación.",
                "Conductor positivo del string cortado por roce mecánico contra el borde vivo del seguidor al girar con viento fuerte.",
                "Interrupción total de circuito abierto en el ramal DC por tirón excesivo y rotura de cubierta en arqueta de paso.",
            ],
            "sol": [
                "Seccionar el string, sustituir el tramo de cable H1Z2Z2-K afectado sin empalmes enterrados y encintar/fijar lejos de aristas.",
                "Colocar tubo corrugado metálico o pasacables antiroedor, verificar continuidad y resistencia de aislamiento del ramal completo.",
                "Reforzar bridas resistentes a UV en la estructura y registrar ensayo de Voc conforme a cadena nominal.",
            ],
            "eval_paraphrase": [
                "Animales han roído el aislamiento del tendido de continua y la línea produce a ratos",
                "Cable cortado por fricción con la chapa del seguidor dejando abierto todo el circuito",
                "Rotura física en la manguera solar dentro de la canaleta con ausencia de circuito cerrado",
            ],
        },
        {
            "cat": "STR_AISLAMIENTO",
            "solucion_resumen": "Localizar fuga a tierra por mitades (bisección), reparar tramo húmedo y validar RISO > 1 MOhm a 1000 V",
            "desc": [
                "Caída de resistencia de aislamiento (RISO = {val} kOhm) en el string tras precipitaciones, causando disparo por fallo a tierra.",
                "Corriente de fuga a estructura metálica en la rama DC detectada al conectar secuencialmente los strings en el inversor.",
                "Ingreso de agua en caja de conexión intermedia con sulfatación de bornas y alarma permanente de aislamiento DC.",
            ],
            "sol": [
                "Aplicar método de bisección midiendo aislamiento con megóhmetro a 1000 V DC para aislar el punto exacto de fuga a tierra.",
                "Secar y sellar la caja afectada, sustituir prensaestopas deteriorados y reemplazar conectores con humedad interna.",
                "Confirmar lectura RISO superior a 1 MOhm en seco y en condición de rocío antes de reconectar el string.",
            ],
            "eval_paraphrase": [
                "Alarma de fuga a tierra localizada en una sola rama solar cuando aparece humedad",
                "Baja resistencia dieléctrica en el cableado de continua tras entrar agua en una caja de paso",
                "Derivación al chasis metálico proveniente de un string en concreto que frena el arranque",
            ],
        },
        {
            "cat": "STR_POLARIDAD",
            "solucion_resumen": "Comprobar polaridad con polímetro DC, corregir intercambio positivo/negativo y revisar fusibles/diodos",
            "desc": [
                "Polaridad invertida en el string tras reciente intervención de mantenimiento; lectura de -{val} V en el cuadro combinador.",
                "El string absorbe corriente inversa procedente de ramas paralelas por intercambio de cables positivo y negativo en la caja DC.",
                "Tensión negativa detectada en puesta en marcha del ramal impidiendo el cierre seguro del seccionador.",
            ],
            "sol": [
                "Desconectar inmediatamente el seccionador bajo procedimiento seguro, identificar conductores con polímetro y corregir la polaridad.",
                "Revisar integridad de los fusibles gPV y diodos de paso de los módulos tras la conexión inversa prolongada.",
                "Etiquetar correctamente cables + y -, medir Voc positiva nominal y confirmar aporte de intensidad equilibrado.",
            ],
            "eval_paraphrase": [
                "Los cables de entrada de la rama quedaron cruzados tras la última revisión y marcan voltaje negativo",
                "Circuito conectado al revés drenando energía desde los ramales contiguos",
                "Error de signo en los polos positivo y negativo dentro de la caja de agrupación solar",
            ],
        },
    ],
    "PANEL": [
        {
            "cat": "PNL_HOTSPOT",
            "solucion_resumen": "Verificar diodos de bypass y termografía; aislar y sustituir panel con punto caliente severo",
            "desc": [
                "Inspección termográfica revela punto caliente localizado ({val}°C) en dos celdas del módulo fotovoltaico con degradación del encapsulante.",
                "Diodo de bypass abierto o en fallo térmico junto con sobretemperatura puntual en la esquina inferior del panel.",
                "Caída de potencia en la curva I-V y mancha parda de quemadura en la lámina trasera (backsheet) provocada por hot-spot persistente.",
            ],
            "sol": [
                "Etiquetar y aislar el panel, comprobar temperatura de diodos de bypass y verificar si la mancha afecta al aislamiento eléctrico.",
                "Sustituir el módulo afectado por unidad equivalente en Voc/Imp para evitar mismatch y registrar número de serie en garantía.",
                "Rehacer conexión MC4 al string, verificar ausencia de sombreados permanentes cercanos y confirmar temperatura normal en termografía.",
            ],
            "eval_paraphrase": [
                "Cámara infrarroja marca una zona excesivamente caliente quemando la capa posterior de un módulo",
                "Celda solar sobrecalentada que marca anomalía térmica frente al resto de placas vecinas",
                "Decoloración térmica por hot-spot en una placa con fallo del diodo derivador",
            ],
        },
        {
            "cat": "PNL_VIDRIO",
            "solucion_resumen": "Desconectar panel fracturado por seguridad eléctrica, retirar vidrio dañado y reemplazar módulo completo",
            "desc": [
                "Rotura del vidrio templado frontal del panel por impacto de granizo ({val} mm), con riesgo de entrada de agua y fallo de aislamiento.",
                "Microfisuras severas en telaraña extendidas por toda la superficie del módulo tras golpe durante labores de desbroce.",
                "Panel agrietado desde esquina inferior derecha con disminución apreciable de producción y exposición de celdas.",
            ],
            "sol": [
                "Usar EPI aislantes, desconectar y puentear temporalmente o retirar el módulo fracturado para impedir fugas a tierra.",
                "Instalar panel nuevo con características eléctricas compatibles, apretar grapas al par especificado y gestionar residuo fotovoltaico.",
                "Ejecutar ensayo de aislamiento del string completo después del cambio y actualizar inventario de números de serie.",
            ],
            "eval_paraphrase": [
                "Cristal delantero resquebrajado por pedrisco en una placa solar con peligro de filtración",
                "Superficie frontal astillada tras proyección de piedra durante limpieza de maleza",
                "Módulo roto físicamente con grietas múltiples que deja vulnerables las células",
            ],
        },
        {
            "cat": "PNL_PID",
            "solucion_resumen": "Confirmar PID con electroluminiscencia/curva I-V, activar caja anti-PID y sustituir módulos muy degradados",
            "desc": [
                "Degradación inducida por potencial (PID) confirmada mediante electroluminiscencia en el módulo del extremo negativo del string (-{val} % potencia).",
                "Pérdida progresiva de tensión de máxima potencia (Vmp) y corriente reducida en paneles sometidos a alta tensión negativa respecto a tierra.",
                "Curva I-V escalonada con fuerte caída del factor de llenado (fill factor) compatible con envejecimiento PID acelerado.",
            ],
            "sol": [
                "Ejecutar ensayo nocturno de polarización inversa (anti-PID box) durante varias semanas para evaluar recuperación del módulo.",
                "Sustituir las placas con pérdida irreversible superior al 15 % respecto a ficha técnica y comprobar puesta a tierra funcional.",
                "Revisar ventilación del bastidor y registrar nueva curva I-V de control para seguir la evolución de la degradación.",
            ],
            "eval_paraphrase": [
                "Envejecimiento eléctrico prematuro en módulo próximo al polo negativo con caída acusada de rendimiento",
                "Pérdida acumulativa de eficiencia detectada en prueba de electroluminiscencia compatible con degradación por potencial",
                "Curva de tensión-corriente muy degradada en placas sometidas a diferencia de voltaje a tierra",
            ],
        },
        {
            "cat": "PNL_SOMBRA_SUCIEDAD",
            "solucion_resumen": "Realizar limpieza con agua desmineralizada y cepillo suave, eliminar obstáculo/maleza y verificar recuperación",
            "desc": [
                "Acumulación severa de polvo del desierto y deposiciones de aves cubriendo un {val} % de la superficie del panel, con caída de corriente.",
                "Sombreado permanente proyectado por crecimiento de vegetación alta en el borde inferior del módulo durante las horas centrales.",
                "Capa incrustada de suciedad agrícola y polen que activa continuamente el diodo de bypass reduciendo la producción del panel.",
            ],
            "sol": [
                "Efectuar lavado controlado con agua desmineralizada y cepillo de cerdas blandas en horas de baja temperatura superficial.",
                "Desbrozar o reubicar el obstáculo causante de sombra y comprobar que los diodos de bypass vuelven a estado inactivo.",
                "Comparar producción del panel antes y después de la limpieza y revisar periodicidad del plan de mantenimiento.",
            ],
            "eval_paraphrase": [
                "Costra de barro y excrementos de pájaro tapando buena parte del cristal del módulo",
                "Vegetación creciendo delante de la placa que proyecta sombra fija y hunde la corriente",
                "Suciedad pegada sobre el vidrio que merma el aporte del panel en pleno día",
            ],
        },
        {
            "cat": "PNL_CAJA_DIODOS",
            "solucion_resumen": "Revisar estanqueidad de la caja de conexiones trasera, sustituir diodo/caja o reemplazar el módulo completo",
            "desc": [
                "Caja de conexiones trasera del panel despegada y con presencia de humedad interna, provocando oxidación en bornes ({val} mV de caída).",
                "Diodo de bypass en cortocircuito dentro de la junction box que anula un tercio de las celdas del módulo fotovoltaico.",
                "Quemadura localizada en la tapa de la caja de diodos del panel detectada durante inspección de mantenimiento preventivo.",
            ],
            "sol": [
                "Desconectar el módulo del string, evaluar daño en lámina trasera y sustituir la caja de diodos o el panel completo si hay daño estructural.",
                "Reemplazar el diodo de bypass averiado respetando polaridad, resellar con silicona neutra fotovoltaica y comprobar caída de tensión.",
                "Validar aislamiento eléctrico a 1000 V y verificar funcionamiento homogéneo del string con termografía.",
            ],
            "eval_paraphrase": [
                "La cajita de conexiones posterior del módulo está suelta y sulfatada por condensación",
                "Un tercio de la placa no rinde al quedarse en corto un diodo interno en la parte trasera",
                "Marcas de calor y plástico deteriorado en la junction box situada detrás del panel",
            ],
        },
    ],
}

PLANT_NAMES = [
    "Almería Sol", "Andévalo Norte", "Antequera I", "Aranjuez Sur", "Badajoz Llano",
    "Baza Sierra", "Carmona Vega", "Cartagena Mar", "Ciudad Real II", "Córdoba Campiña",
    "Cuenca Alta", "Don Benito", "Écija Horizonte", "Elche Palmeral", "Granada Meseta",
    "Guadix Altitud", "Huelva Costa", "Jaén Olivar", "Jerez Bahía", "Lorca Valle",
    "Mérida Luz", "Murcia Segura", "Níjar Este", "Ocaña Meseta", "Osuna Viento",
    "Plasencia Sur", "Puertollano", "Sevilla Este FV", "Tabernas Alfa", "Talavera Oeste",
    "Tarancón Sol", "Toledo Tajo", "Tomelloso I", "Totana Sierra", "Utrera Llano",
    "Valdepeñas", "Yecla Altiplano", "Zafra Norte", "Zamora Duero", "Zaragoza Ebro",
]

ESTADOS_PARTE = [("CERRADO", 0.85), ("EN_CURSO", 0.10), ("ABIERTO", 0.05)]


def weighted_choice(rng: random.Random, options: list[tuple[str, float]]) -> str:
    r = rng.random()
    acc = 0.0
    for val, prob in options:
        acc += prob
        if r <= acc:
            return val
    return options[-1][0]


def sha256_ids(ids: list[int]) -> str:
    payload = ",".join(str(x) for x in sorted(ids)).encode("utf-8")
    return hashlib.sha256(payload).hexdigest()


def file_sha256(path: pathlib.Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def distribute_panels_per_string(
    rng: random.Random,
    n_plantas: int,
    inv_per_plant: int,
    str_per_inv: int,
    total_panels: int,
    limit_plant_panels: int | None,
) -> dict[int, list[int]]:
    strings_per_plant = inv_per_plant * str_per_inv
    result: dict[int, list[int]] = {}

    if limit_plant_panels is not None:
        base_lim, rem_lim = divmod(limit_plant_panels, strings_per_plant)
        arr = [base_lim + (1 if i < rem_lim else 0) for i in range(strings_per_plant)]
        result[1] = arr
        remaining_plants = list(range(2, n_plantas + 1))
        remaining_panels = total_panels - limit_plant_panels
    else:
        remaining_plants = list(range(1, n_plantas + 1))
        remaining_panels = total_panels

    total_rem_strings = len(remaining_plants) * strings_per_plant
    base_p, _ = divmod(remaining_panels, total_rem_strings)
    min_p = max(1, base_p - 4)
    max_p = base_p + 4

    flat: list[int] = []
    for _ in remaining_plants:
        plant_bias = rng.randint(-1, 1)
        for _ in range(strings_per_plant):
            val = base_p + plant_bias + rng.randint(-1, 1)
            val = max(min_p, min(max_p, val))
            flat.append(val)

    diff = remaining_panels - sum(flat)
    n_flat = len(flat)
    while diff != 0:
        idx = rng.randrange(n_flat)
        if diff > 0 and flat[idx] < max_p:
            flat[idx] += 1
            diff -= 1
        elif diff < 0 and flat[idx] > min_p:
            flat[idx] -= 1
            diff += 1

    pos = 0
    for p_idx in remaining_plants:
        result[p_idx] = flat[pos : pos + strings_per_plant]
        pos += strings_per_plant

    return result


def generar(escala: str, seed: int, out_dir: pathlib.Path, tests_dir: pathlib.Path, escribir_tests: bool) -> dict:
    rng = random.Random(seed)
    out_dir.mkdir(parents=True, exist_ok=True)
    if escribir_tests:
        tests_dir.mkdir(parents=True, exist_ok=True)

    if escala == "full":
        n_plantas = 40
        inv_per_plant = 10
        str_per_inv = 20
        total_activos = 200_000
        n_partes = 15_000
        contratos_per_plant = 3
        limit_plant_panels = 5_000
    else:
        n_plantas = 4
        inv_per_plant = 4
        str_per_inv = 10
        total_activos = 2_000
        n_partes = 150
        contratos_per_plant = 3
        limit_plant_panels = None

    n_inv = n_plantas * inv_per_plant
    n_str = n_inv * str_per_inv
    n_paneles = total_activos - n_plantas - n_inv - n_str
    assert n_paneles > 0, "Configuración de activos inválida"

    panel_dist = distribute_panels_per_string(
        rng, n_plantas, inv_per_plant, str_per_inv, n_paneles, limit_plant_panels
    )

    activos: list[tuple] = []
    activos_by_id: dict[int, tuple] = {}
    relaciones: list[tuple] = []

    plantas_ids: list[int] = []
    inversores_by_plant: dict[int, list[int]] = defaultdict(list)
    strings_by_plant: dict[int, list[int]] = defaultdict(list)
    panels_by_plant: dict[int, list[int]] = defaultdict(list)
    strings_by_inv: dict[int, list[int]] = defaultdict(list)
    panels_by_str: dict[int, list[int]] = defaultdict(list)
    asset_plant: dict[int, int] = {}

    next_asset_id = 1
    next_rel_id = 1
    plant_structs = {}

    for p_idx in range(1, n_plantas + 1):
        p_id = next_asset_id
        next_asset_id += 1
        plantas_ids.append(p_id)
        asset_plant[p_id] = p_id

        p_name = PLANT_NAMES[p_idx - 1] if p_idx <= len(PLANT_NAMES) else f"Planta Solar {p_idx:03d}"
        p_code = f"PLT-{p_idx:03d}"

        inv_records = []
        plant_ac_kw = 0.0
        str_cursor = 0

        for i_idx in range(1, inv_per_plant + 1):
            i_id = next_asset_id
            next_asset_id += 1
            inversores_by_plant[p_id].append(i_id)
            asset_plant[i_id] = p_id
            i_code = f"INV-{p_idx:03d}-{i_idx:02d}"

            str_records = []
            inv_dc_kw = 0.0

            for s_idx in range(1, str_per_inv + 1):
                s_id = next_asset_id
                next_asset_id += 1
                strings_by_plant[p_id].append(s_id)
                strings_by_inv[i_id].append(s_id)
                asset_plant[s_id] = p_id
                s_code = f"STR-{p_idx:03d}-{i_idx:02d}-{s_idx:02d}"

                k_panels = panel_dist[p_idx][str_cursor]
                str_cursor += 1
                pnl_records = []
                str_dc_kw = 0.0

                for pn_idx in range(1, k_panels + 1):
                    pn_id = next_asset_id
                    next_asset_id += 1
                    panels_by_plant[p_id].append(pn_id)
                    panels_by_str[s_id].append(pn_id)
                    asset_plant[pn_id] = p_id

                    pn_kw = rng.choice((0.450, 0.455, 0.500, 0.545, 0.550))
                    str_dc_kw += pn_kw
                    pn_code = f"PNL-{p_idx:03d}-{i_idx:02d}-{s_idx:02d}-{pn_idx:03d}"
                    pnl_estado = "OPERATIVO" if rng.random() > 0.008 else "MANTENIMIENTO"
                    rec = (pn_id, pn_code, f"Panel {p_name} I{i_idx:02d}S{s_idx:02d}-{pn_idx:03d}", "PANEL", round(pn_kw, 3), pnl_estado)
                    pnl_records.append(rec)

                str_dc_kw = round(str_dc_kw, 3)
                inv_dc_kw += str_dc_kw
                s_estado = "OPERATIVO" if rng.random() > 0.015 else "MANTENIMIENTO"
                s_rec = (s_id, s_code, f"String {p_name} I{i_idx:02d}-{s_idx:02d}", "STRING", str_dc_kw, s_estado)
                str_records.append((s_rec, pnl_records))

            inv_ac_kw = round(max(10.0, inv_dc_kw / 1.18), 3)
            plant_ac_kw += inv_ac_kw
            i_estado = "OPERATIVO" if rng.random() > 0.02 else "MANTENIMIENTO"
            i_rec = (i_id, i_code, f"Inversor {p_name} #{i_idx:02d}", "INVERSOR", inv_ac_kw, i_estado)
            inv_records.append((i_rec, str_records))

        plant_ac_kw = round(plant_ac_kw, 3)
        p_rec = (p_id, p_code, f"Planta Fotovoltaica {p_name}", "PLANTA", plant_ac_kw, "OPERATIVO")
        plant_structs[p_idx] = (p_rec, inv_records)

    clean_edges: list[tuple[int, int, str]] = []
    for p_idx in range(1, n_plantas + 1):
        p_rec, inv_records = plant_structs[p_idx]
        activos.append(p_rec)
        activos_by_id[p_rec[0]] = p_rec
        for i_rec, str_records in inv_records:
            activos.append(i_rec)
            activos_by_id[i_rec[0]] = i_rec
            clean_edges.append((p_rec[0], i_rec[0], "PLANTA_INVERSOR"))
            for s_rec, pnl_records in str_records:
                activos.append(s_rec)
                activos_by_id[s_rec[0]] = s_rec
                clean_edges.append((i_rec[0], s_rec[0], "INVERSOR_STRING"))
                for pn_rec in pnl_records:
                    activos.append(pn_rec)
                    activos_by_id[pn_rec[0]] = pn_rec
                    clean_edges.append((s_rec[0], pn_rec[0], "STRING_PANEL"))

    edges_to_remove: set[tuple[int, int, str]] = set()
    edges_to_add: list[tuple[int, int, str]] = []
    anomalias: list[dict] = []

    if escala == "full":
        p36 = plantas_ids[35]
        for k in range(5):
            inv_k = inversores_by_plant[p36][k]
            str_k = strings_by_inv[inv_k][0]
            pnl_k = panels_by_str[str_k][0]
            edges_to_remove.add((str_k, pnl_k, "STRING_PANEL"))
            anomalias.append({
                "id_anomalia": len(anomalias) + 1,
                "categoria": "HUERFANO_PANEL",
                "id_activo": pnl_k,
                "codigo_activo": activos_by_id[pnl_k][1],
                "detalle": f"Panel sin arista entrante desde {activos_by_id[str_k][1]} (PLT-036)",
                "id_origen_ciclo": "",
                "id_destino_ciclo": "",
            })

        p37 = plantas_ids[36]
        for k in range(2):
            inv_k = inversores_by_plant[p37][k]
            str_k = strings_by_inv[inv_k][0]
            edges_to_remove.add((inv_k, str_k, "INVERSOR_STRING"))
            anomalias.append({
                "id_anomalia": len(anomalias) + 1,
                "categoria": "HUERFANO_STRING",
                "id_activo": str_k,
                "codigo_activo": activos_by_id[str_k][1],
                "detalle": f"String sin arista entrante desde {activos_by_id[inv_k][1]} (PLT-037)",
                "id_origen_ciclo": "",
                "id_destino_ciclo": "",
            })

        p38 = plantas_ids[37]
        inv38 = inversores_by_plant[p38][0]
        str38 = strings_by_inv[inv38][0]
        pnl38 = panels_by_str[str38][0]
        edges_to_add.append((pnl38, inv38, "STRING_PANEL"))
        anomalias.append({
            "id_anomalia": len(anomalias) + 1,
            "categoria": "CICLO_3_NODOS",
            "id_activo": pnl38,
            "codigo_activo": activos_by_id[pnl38][1],
            "detalle": f"Ciclo {activos_by_id[inv38][1]}->{activos_by_id[str38][1]}->{activos_by_id[pnl38][1]}->{activos_by_id[inv38][1]}",
            "id_origen_ciclo": pnl38,
            "id_destino_ciclo": inv38,
        })

        p39 = plantas_ids[38]
        inv39 = inversores_by_plant[p39][0]
        str39a = strings_by_inv[inv39][0]
        str39b = strings_by_inv[inv39][1]
        edges_to_add.append((str39a, str39b, "INVERSOR_STRING"))
        edges_to_add.append((str39b, str39a, "INVERSOR_STRING"))
        anomalias.append({
            "id_anomalia": len(anomalias) + 1,
            "categoria": "CICLO_2_NODOS_STRING",
            "id_activo": str39a,
            "codigo_activo": activos_by_id[str39a][1],
            "detalle": f"Ciclo mutuo {activos_by_id[str39a][1]}<->{activos_by_id[str39b][1]} (PLT-039)",
            "id_origen_ciclo": str39a,
            "id_destino_ciclo": str39b,
        })

        p40 = plantas_ids[39]
        inv40 = inversores_by_plant[p40][0]
        edges_to_add.append((inv40, p40, "PLANTA_INVERSOR"))
        anomalias.append({
            "id_anomalia": len(anomalias) + 1,
            "categoria": "CICLO_2_NODOS_PLANTA",
            "id_activo": inv40,
            "codigo_activo": activos_by_id[inv40][1],
            "detalle": f"Ciclo mutuo {activos_by_id[p40][1]}<->{activos_by_id[inv40][1]} (PLT-040)",
            "id_origen_ciclo": inv40,
            "id_destino_ciclo": p40,
        })
    else:
        p_last = plantas_ids[-1]
        inv_l = inversores_by_plant[p_last][0]
        str_l1 = strings_by_inv[inv_l][0]
        str_l2 = strings_by_inv[inv_l][1]
        pnl_l = panels_by_str[str_l1][0]
        edges_to_remove.add((str_l1, pnl_l, "STRING_PANEL"))
        edges_to_add.append((str_l1, str_l2, "INVERSOR_STRING"))
        edges_to_add.append((str_l2, str_l1, "INVERSOR_STRING"))
        anomalias.append({"id_anomalia": 1, "categoria": "HUERFANO_PANEL", "id_activo": pnl_l, "codigo_activo": activos_by_id[pnl_l][1], "detalle": "Smoke test orphan", "id_origen_ciclo": "", "id_destino_ciclo": ""})
        anomalias.append({"id_anomalia": 2, "categoria": "CICLO_2_NODOS_STRING", "id_activo": str_l1, "codigo_activo": activos_by_id[str_l1][1], "detalle": "Smoke test cycle", "id_origen_ciclo": str_l1, "id_destino_ciclo": str_l2})

    final_edges = [e for e in clean_edges if e not in edges_to_remove] + edges_to_add
    for e_orig, e_dest, e_tipo in final_edges:
        relaciones.append((next_rel_id, e_orig, e_dest, e_tipo))
        next_rel_id += 1

    contratos: list[tuple] = []
    contratos_by_plant: dict[int, list[tuple]] = defaultdict(list)
    next_ctr_id = 1
    for p_idx, p_id in enumerate(plantas_ids, start=1):
        for c_num in range(1, contratos_per_plant + 1):
            if c_num in (1, 2):
                f_ini = dt.date(rng.randint(2022, 2025), rng.randint(1, 12), rng.randint(1, 28))
                f_fin = dt.date(rng.randint(2027, 2033), rng.randint(1, 12), rng.randint(1, 28))
                c_estado = "VIGENTE"
            else:
                if rng.random() < 0.7:
                    f_ini = dt.date(rng.randint(2023, 2025), rng.randint(1, 12), rng.randint(1, 28))
                    f_fin = dt.date(rng.randint(2028, 2035), rng.randint(1, 12), rng.randint(1, 28))
                    c_estado = "VIGENTE"
                elif rng.random() < 0.5:
                    f_ini = dt.date(2020, rng.randint(1, 12), rng.randint(1, 28))
                    f_fin = dt.date(rng.randint(2024, 2025), rng.randint(1, 12), rng.randint(1, 28))
                    c_estado = "VENCIDO"
                else:
                    f_ini = dt.date(2027, rng.randint(2, 12), rng.randint(1, 28))
                    f_fin = dt.date(2032, rng.randint(1, 12), rng.randint(1, 28))
                    c_estado = "PROGRAMADO"
            precio = round(rng.uniform(0.04200, 0.09800), 5)
            code = f"CTR-{p_idx:03d}-{chr(64 + c_num)}"
            c_rec = (next_ctr_id, p_id, code, precio, f_ini.isoformat(), f_fin.isoformat(), c_estado)
            contratos.append(c_rec)
            contratos_by_plant[p_id].append(c_rec)
            next_ctr_id += 1

    tipo_targets = [
        ("PLANTA", int(n_partes * 0.10)),
        ("INVERSOR", int(n_partes * 0.30)),
        ("STRING", int(n_partes * 0.30)),
    ]
    tipo_targets.append(("PANEL", n_partes - sum(x[1] for x in tipo_targets)))

    pool_by_tipo = {
        "PLANTA": list(plantas_ids),
        "INVERSOR": [aid for aid, rec in activos_by_id.items() if rec[3] == "INVERSOR"],
        "STRING": [aid for aid, rec in activos_by_id.items() if rec[3] == "STRING"],
        "PANEL": [aid for aid, rec in activos_by_id.items() if rec[3] == "PANEL"],
    }

    start_ord = dt.date(2022, 1, 1).toordinal()
    end_ord = dt.date(2026, 12, 15).toordinal()
    estaciones = ["en jornada de mañana", "durante pico solar", "tras racha de viento", "con humedad elevada", "en revisión preventiva", "tras tormenta eléctrica"]
    partes: list[tuple] = []
    partes_ref: list[tuple] = []
    next_parte_id = 1

    for tipo, count in tipo_targets:
        cats = TAXONOMIA[tipo]
        pool = pool_by_tipo[tipo]
        for _ in range(count):
            cat_info = rng.choice(cats)
            aid = rng.choice(pool)
            code_act = activos_by_id[aid][1]
            val = rng.randint(15, 95) if cat_info["cat"] != "STR_POLARIDAD" else rng.randint(600, 1450)
            if cat_info["cat"] in ("INV_VENTILACION", "STR_MC4", "PNL_HOTSPOT"):
                val = rng.randint(72, 118)
            elif cat_info["cat"] == "PLT_SUBESTACION":
                val = rng.randint(14, 24)
            elif cat_info["cat"] == "PNL_VIDRIO":
                val = rng.randint(18, 45)
            desc_base = rng.choice(cat_info["desc"]).format(val=val)
            ctx = rng.choice(estaciones)
            descripcion = f"[{code_act}] {desc_base} Observado {ctx} (medida ref. #{rng.randint(100, 999)})."
            solucion = rng.choice(cat_info["sol"])
            fecha = dt.date.fromordinal(rng.randint(start_ord, end_ord)).isoformat()
            estado = weighted_choice(rng, ESTADOS_PARTE)

            partes.append((next_parte_id, aid, descripcion, solucion, fecha, estado))
            partes_ref.append((next_parte_id, cat_info["cat"], tipo, aid, asset_plant[aid]))
            next_parte_id += 1

    paired = list(zip(partes, partes_ref))
    rng.shuffle(paired)
    partes = []
    partes_ref = []
    for new_id, (p_row, r_row) in enumerate(paired, start=1):
        partes.append((new_id, p_row[1], p_row[2], p_row[3], p_row[4], p_row[5]))
        partes_ref.append((new_id, r_row[1], r_row[2], r_row[3], r_row[4]))

    usuario_planta: list[tuple] = []
    if escala == "full":
        asignaciones = [
            ("TECNICO_01", plantas_ids[0:5]),
            ("TECNICO_02", plantas_ids[5:10]),
            ("TECNICO_03", plantas_ids[10:15]),
        ]
    else:
        asignaciones = [
            ("TECNICO_01", plantas_ids[0:1]),
            ("TECNICO_02", plantas_ids[1:2]),
            ("TECNICO_03", plantas_ids[2:3]),
        ]
    for usr, plts in asignaciones:
        for pid in plts:
            usuario_planta.append((usr, pid, "2026-12-19"))

    children: dict[int, list[int]] = defaultdict(list)
    parents: dict[int, list[int]] = defaultdict(list)
    for _, u, v, _ in relaciones:
        children[u].append(v)
        parents[v].append(u)

    def bfs_downstream(root: int) -> tuple[list[int], list[int], float, list[int]]:
        visited = {root}
        q = deque([root])
        downstream: list[int] = []
        while q:
            curr = q.popleft()
            for nxt in children.get(curr, ()):
                if nxt not in visited:
                    visited.add(nxt)
                    downstream.append(nxt)
                    q.append(nxt)

        all_impacted = sorted(visited)
        paneles = [aid for aid in all_impacted if activos_by_id[aid][3] == "PANEL"]
        pot_kw = round(sum(activos_by_id[aid][4] for aid in paneles), 3)

        vis_up = {root}
        qu = deque([root])
        while qu:
            curr = qu.popleft()
            for prv in parents.get(curr, ()):
                if prv not in vis_up:
                    vis_up.add(prv)
                    qu.append(prv)
        plantas_alc = sorted(aid for aid in vis_up if activos_by_id[aid][3] == "PLANTA")
        return downstream, paneles, pot_kw, plantas_alc

    def build_case_row(case_id: str, grupo: str, escenario: str, aid: int, cat_info: dict | None, texto: str) -> dict:
        rec = activos_by_id[aid]
        downstream, paneles, pot_kw, plantas_alc = bfs_downstream(aid)
        impacted_all = sorted([aid] + downstream)
        ctr_ids = sorted(c[0] for pid in plantas_alc for c in contratos_by_plant.get(pid, ()))
        return {
            "id_caso": case_id,
            "grupo": grupo,
            "tipo_escenario": escenario,
            "id_activo": aid,
            "codigo_activo": rec[1],
            "tipo_activo": rec[3],
            "id_planta_origen": asset_plant[aid],
            "consulta_texto": texto,
            "categoria_esperada": cat_info["cat"] if cat_info else "CALIDAD_GRAFO",
            "solucion_esperada": cat_info["solucion_resumen"] if cat_info else "Verificar integridad del grafo (huérfano/ciclo)",
            "aguas_abajo_count": len(downstream),
            "activos_impacto_total": len(impacted_all),
            "paneles_afectados_count": len(paneles),
            "potencia_perdida_kw": f"{pot_kw:.3f}",
            "contratos_afectados_ids": ";".join(str(x) for x in ctr_ids),
            "contratos_count": len(ctr_ids),
            "activos_hash_sha256": sha256_ids(impacted_all),
        }

    def write_csv(path: pathlib.Path, header: list[str], rows: list[tuple]) -> str:
        with path.open("w", newline="", encoding="utf-8") as f:
            w = csv.writer(f)
            w.writerow(header)
            w.writerows(rows)
        return file_sha256(path)

    checksums = {
        "activos.csv": write_csv(
            out_dir / "activos.csv",
            ["id_activo", "codigo_activo", "nombre", "tipo", "potencia_kw", "estado"],
            activos,
        ),
        "relaciones.csv": write_csv(
            out_dir / "relaciones.csv",
            ["id_relacion", "id_origen", "id_destino", "tipo_relacion"],
            relaciones,
        ),
        "contratos.csv": write_csv(
            out_dir / "contratos.csv",
            ["id_contrato", "id_planta", "codigo_contrato", "precio_kwh", "fecha_inicio", "fecha_fin", "estado"],
            contratos,
        ),
        "partes_averia.csv": write_csv(
            out_dir / "partes_averia.csv",
            ["id_parte", "id_activo", "descripcion", "solucion", "fecha_averia", "estado"],
            partes,
        ),
        "usuario_planta.csv": write_csv(
            out_dir / "usuario_planta.csv",
            ["usuario", "id_planta", "fecha_asignacion"],
            usuario_planta,
        ),
        "partes_referencia.csv": write_csv(
            out_dir / "partes_referencia.csv",
            ["id_parte", "categoria_averia", "tipo_activo", "id_activo", "id_planta"],
            partes_ref,
        ),
    }

    if escribir_tests:
        clean_plants = plantas_ids[:35] if escala == "full" else plantas_ids[:-1]

        averias_rows: list[dict] = []
        limit_targets = clean_plants[:4] if escala == "full" else clean_plants[:1]
        for idx_l, pid in enumerate(limit_targets):
            cat_info = TAXONOMIA["PLANTA"][idx_l % len(TAXONOMIA["PLANTA"])]
            txt = cat_info["eval_paraphrase"][idx_l % len(cat_info["eval_paraphrase"])]
            averias_rows.append(
                build_case_row(f"AV-{len(averias_rows)+1:03d}", "ACEPTACION", "LIMITE", pid, cat_info, txt)
            )

        remaining = 50 - len(averias_rows)
        n_inv_cases = 22
        n_str_cases = 14
        n_pnl_cases = remaining - n_inv_cases - n_str_cases

        inv_pool = [i for pid in clean_plants for i in inversores_by_plant[pid]]
        str_pool = [s for pid in clean_plants for s in strings_by_plant[pid]]
        pnl_pool = [pn for pid in clean_plants for pn in panels_by_plant[pid]]

        for j in range(n_inv_cases):
            aid = inv_pool[(j * 7) % len(inv_pool)]
            cat_info = TAXONOMIA["INVERSOR"][j % len(TAXONOMIA["INVERSOR"])]
            txt = cat_info["eval_paraphrase"][j % len(cat_info["eval_paraphrase"])]
            averias_rows.append(
                build_case_row(f"AV-{len(averias_rows)+1:03d}", "ACEPTACION", "NORMAL", aid, cat_info, txt)
            )
        for j in range(n_str_cases):
            aid = str_pool[(j * 173) % len(str_pool)]
            cat_info = TAXONOMIA["STRING"][j % len(TAXONOMIA["STRING"])]
            txt = cat_info["eval_paraphrase"][j % len(cat_info["eval_paraphrase"])]
            averias_rows.append(
                build_case_row(f"AV-{len(averias_rows)+1:03d}", "ACEPTACION", "NORMAL", aid, cat_info, txt)
            )
        for j in range(n_pnl_cases):
            aid = pnl_pool[(j * 997) % len(pnl_pool)]
            cat_info = TAXONOMIA["PANEL"][j % len(TAXONOMIA["PANEL"])]
            txt = cat_info["eval_paraphrase"][j % len(cat_info["eval_paraphrase"])]
            averias_rows.append(
                build_case_row(f"AV-{len(averias_rows)+1:03d}", "ACEPTACION", "NORMAL", aid, cat_info, txt)
            )

        preguntas_rows = [dict(r, id_caso=f"PRG-{i:03d}") for i, r in enumerate(averias_rows, start=1)]

        for j in range(60):
            if j < 10:
                t = "PLANTA"
                aid = rng.choice(clean_plants)
            elif j < 30:
                t = "INVERSOR"
                aid = rng.choice(inv_pool)
            elif j < 45:
                t = "STRING"
                aid = rng.choice(str_pool)
            else:
                t = "PANEL"
                aid = rng.choice(pnl_pool)
            cat_info = TAXONOMIA[t][j % len(TAXONOMIA[t])]
            txt = cat_info["eval_paraphrase"][(j // len(TAXONOMIA[t])) % len(cat_info["eval_paraphrase"])]
            preguntas_rows.append(
                build_case_row(f"PRG-{len(preguntas_rows)+1:03d}", "GENERAL", "NORMAL", aid, cat_info, txt)
            )

        for anom in anomalias[:10]:
            aid = int(anom["id_activo"])
            tipo_a = activos_by_id[aid][3]
            cat_info = TAXONOMIA[tipo_a][0]
            txt = f"Incidencia en activo con anomalía topológica ({anom['categoria']}): {cat_info['eval_paraphrase'][0]}"
            row = build_case_row(f"PRG-{len(preguntas_rows)+1:03d}", "TRAMPA", "TRAMPA", aid, cat_info, txt)
            row["categoria_esperada"] = anom["categoria"]
            preguntas_rows.append(row)

        def write_dicts(path: pathlib.Path, fieldnames: list[str], dicts: list[dict]) -> str:
            with path.open("w", newline="", encoding="utf-8") as f:
                w = csv.DictWriter(f, fieldnames=fieldnames)
                w.writeheader()
                w.writerows(dicts)
            return file_sha256(path)

        case_fields = [
            "id_caso", "grupo", "tipo_escenario", "id_activo", "codigo_activo",
            "tipo_activo", "id_planta_origen", "consulta_texto", "categoria_esperada",
            "solucion_esperada", "aguas_abajo_count", "activos_impacto_total",
            "paneles_afectados_count", "potencia_perdida_kw", "contratos_afectados_ids",
            "contratos_count", "activos_hash_sha256",
        ]
        anom_fields = [
            "id_anomalia", "categoria", "id_activo", "codigo_activo",
            "detalle", "id_origen_ciclo", "id_destino_ciclo",
        ]
        checksums["tests/averias.csv"] = write_dicts(tests_dir / "averias.csv", case_fields, averias_rows)
        checksums["tests/preguntas.csv"] = write_dicts(tests_dir / "preguntas.csv", case_fields, preguntas_rows)
        checksums["tests/anomalias_esperadas.csv"] = write_dicts(tests_dir / "anomalias_esperadas.csv", anom_fields, anomalias)

    summary = {
        "escala": escala,
        "seed": seed,
        "plantas": len(plantas_ids),
        "inversores": n_inv,
        "strings": n_str,
        "paneles": n_paneles,
        "activos_total": len(activos),
        "plt_001_paneles": len(panels_by_plant[plantas_ids[0]]),
        "relaciones_total": len(relaciones),
        "contratos_total": len(contratos),
        "partes_total": len(partes),
        "usuario_planta_total": len(usuario_planta),
        "anomalias_total": len(anomalias),
        "checksums": checksums,
    }
    (out_dir / "manifest.json").write_text(json.dumps(summary, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    return summary


def main() -> None:
    parser = argparse.ArgumentParser(description="Generador sintético reproducible de SolarSur (Caso 16)")
    parser.add_argument("--escala", choices=("small", "full"), default="full")
    parser.add_argument("--seed", type=int, default=42)
    parser.add_argument("--out-dir", type=pathlib.Path, default=pathlib.Path("datos/generados"))
    parser.add_argument("--tests-dir", type=pathlib.Path, default=pathlib.Path("tests"))
    parser.add_argument("--sin-tests", action="store_true", help="No sobrescribir archivos en tests/")
    args = parser.parse_args()

    escribir_tests = (args.escala == "full") and (not args.sin_tests)
    summary = generar(args.escala, args.seed, args.out_dir, args.tests_dir, escribir_tests)
    print(json.dumps(summary, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
