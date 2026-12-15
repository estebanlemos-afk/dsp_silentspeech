function diagnosticoVAD(ruta)
% DIAGNOSTICOVAD  Muestra qué ventanas detecta el VAD en una grabación guardada por la app.
%   diagnosticoVAD('C:\...\down_S11_20261214_153000.mat')
%   Imprime cuántas ventanas hay, cuántas son activas y la razón RMS/piso máxima; dibuja la razón
%   por ventana con los umbrales on/off. Sirve para ajustar vadIniciar.m (on, off, hold).
    K   = constantesEMG();
    sen = leerSenalesGuardadas(ruta);
    if numel(sen) < 2, error('El archivo necesita 2 canales (A y B).'); end
    a = sen(1);  b = sen(2);
    xa = a.x;  xb = b.x;
    if ~isempty(a.cruda) && ~isempty(b.cruda)
        xa = filtroEMGFase0(a.cruda, K.fs);  xb = filtroEMGFase0(b.cruda, K.fs);
    end
    L = round(K.ventanaSeg * K.fs);
    H = max(1, round(L * (1 - K.solapePct / 100)));
    F = EMGClasif.extraerLote(xa, xb, L, H);
    r2  = F(:, [1 9]);
    st0 = vadIniciar(r2);
    act = vadEMG(r2, st0);
    razon = max(r2 ./ st0.piso, [], 2);
    t = (0:size(F, 1) - 1)' * H / K.fs;

    fprintf('Ventanas: %d | activas: %d (%.0f %%)\n', numel(act), nnz(act), 100 * mean(act));
    fprintf('Piso de ruido (RMS): A = %.3g  B = %.3g\n', st0.piso);
    fprintf('Razón RMS/piso: mediana %.2f | máxima %.2f | umbrales on %.2f, off %.2f\n', ...
        median(razon), max(razon), st0.on, st0.off);
    if max(razon) < st0.on
        fprintf('-> El pico nunca supera "on": baja st.on en vadIniciar.m a ~%.2f.\n', 0.8 * max(razon));
    elseif mean(act) > 0.7
        fprintf('-> Casi todo es "actividad": el piso es alto o hay ruido; sube on/off.\n');
    end

    figure('Name', 'Diagnóstico VAD');
    plot(t, razon, '-o', 'MarkerSize', 3);  hold on;
    plot(t(act), razon(act), 'o', 'MarkerFaceColor', [0.85 0.33 0.1], 'MarkerEdgeColor', 'none');
    yline(st0.on, '--r', 'on');  yline(st0.off, '--', 'off');
    xlabel('Tiempo [s]');  ylabel('max(RMS / piso)');  grid on;
    title(sprintf('%s - ventanas activas en naranja', a.nombre), 'Interpreter', 'none');
end
