function sos = disenarSOSEMG(fs)
% Pasa-banda 20-450 Hz (Butterworth, orden 4) + notch 60 Hz.
% Si Fs es baja, el límite superior baja a 90 % de Nyquist; el notch se omite si Nyquist < 70 Hz.
    nyq = fs / 2;
    hi  = min(450, 0.9 * nyq);
    if hi <= 25
        error('Fs = %g Hz es demasiado baja para el filtro EMG.', fs);
    end
    [z, p, k] = butter(4, [20 hi] / nyq, 'bandpass');
    sos = zp2sos(z, p, k);
    if nyq > 70
        [z, p, k] = butter(2, [58 62] / nyq, 'stop');
        sos = [sos; zp2sos(z, p, k)];
    end
end