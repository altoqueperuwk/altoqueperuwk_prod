/** Sonido corto y bajo de notificación, generado por el navegador (sin archivos de audio). */
let contexto: AudioContext | null = null;

const obtenerContexto = () => {
    if (typeof window === "undefined" || !window.AudioContext) return null;
    contexto ??= new window.AudioContext();
    return contexto;
};

/** El navegador solo deja sonar después de que la persona haya hecho clic o tecleado en la página. */
export const prepararSonidoAviso = () => {
    const activar = () => void obtenerContexto()?.resume();
    window.addEventListener("pointerdown", activar, { once: true });
    window.addEventListener("keydown", activar, { once: true });
    return () => {
        window.removeEventListener("pointerdown", activar);
        window.removeEventListener("keydown", activar);
    };
};

const VOLUMEN = 0.06;

export const sonarAviso = () => {
    const audio = obtenerContexto();
    if (!audio) return;
    void audio.resume();
    // Dos notas suaves ascendentes.
    [880, 1174.66].forEach((frecuencia, indice) => {
        const inicio = audio.currentTime + indice * 0.14;
        const oscilador = audio.createOscillator();
        const volumen = audio.createGain();
        oscilador.type = "sine";
        oscilador.frequency.value = frecuencia;
        volumen.gain.setValueAtTime(0.0001, inicio);
        volumen.gain.exponentialRampToValueAtTime(VOLUMEN, inicio + 0.02);
        volumen.gain.exponentialRampToValueAtTime(0.0001, inicio + 0.22);
        oscilador.connect(volumen).connect(audio.destination);
        oscilador.start(inicio);
        oscilador.stop(inicio + 0.24);
    });
};
