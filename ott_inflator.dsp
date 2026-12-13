import("stdfaust.lib");

// --- CONTROLES DE LA INTERFAZ ---
inGain    = hslider("[0]Input Gain (dB)", 0, -12, 12, 0.1) : ba.db2linear : si.smoo;

// Sección OTT (primero en la cadena)
ottDepth  = hslider("[1]OTT Depth", 0.35, 0, 1, 0.01) : si.smoo;
ottTime   = hslider("[2]OTT Time", 1.0, 0.1, 3.0, 0.05);
lowGain   = hslider("[3]Graves 0-120Hz (dB)", 0, -12, 12, 0.1) : ba.db2linear : si.smoo;
midGain   = hslider("[4]Medios 120-2500Hz (dB)", 0, -12, 12, 0.1) : ba.db2linear : si.smoo;
highGain  = hslider("[5]Agudos 2500Hz+ (dB)", 0, -12, 12, 0.1) : ba.db2linear : si.smoo;

// Sección Inflator (segundo en la cadena)
infEffect = hslider("[6]Inflator Effect", 0.5, 0, 1, 0.01) : si.smoo;
infCurve  = hslider("[7]Inflator Curve", 0.0, -0.5, 0.5, 0.01) : si.smoo;

outGain   = hslider("[8]Output Gain (dB)", 0, -12, 12, 0.1) : ba.db2linear : si.smoo;

// --- 1. SECCIÓN OTT (3 bandas con corte en 120 Hz y 2500 Hz) ---
ott_band(att, rel, threshDown, threshUp, makeup, x) = x * gain
with {
    env = abs(x) : an.amp_follower_ar(att * ottTime, rel * ottTime) : max(0.00001) : ba.linear2db;
    downDB = min(0.0, (threshDown - env) * 0.85);
    upDB = select2(env > -65.0, 0.0, max(0.0, min(15.0, (threshUp - env) * 0.65)));
    gain = (downDB + upDB + makeup) : ba.db2linear;
};

ott_mono(x) = x * (1.0 - ottDepth) + wet * ottDepth
with {
    wet = x : fi.crossover3LR4(120, 2500) : (
        (ott_band(0.045, 0.250, -25, -40, 4.0) : *(lowGain)),   // Graves (0 - 120 Hz)
        (ott_band(0.022, 0.200, -22, -38, 4.0) : *(midGain)),   // Medios (120 - 2500 Hz)
        (ott_band(0.013, 0.130, -24, -40, 5.0) : *(highGain))   // Agudos (2500 Hz+)
    ) :> _;
};

// --- 2. SECCIÓN INFLATOR (Waveshaper armónico) ---
clip(x) = max(-1.0, min(1.0, x));

inflator_curve(x) = sgn * ((1.5 + infCurve)*s - 2.0*infCurve*s*s + (infCurve - 0.5)*s*s*s)
with {
    c = clip(x);
    s = abs(c);
    sgn = select2(c < 0, 1.0, -1.0);
};

inflator(x) = x * (1.0 - infEffect) + inflator_curve(x) * infEffect;

// --- CADENA ESTÉREO: Input -> OTT -> Inflator -> Output ---
channel = *(inGain) : ott_mono : inflator : *(outGain) : clip;
process = channel, channel;
