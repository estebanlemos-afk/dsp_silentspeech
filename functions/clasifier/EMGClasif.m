classdef EMGClasif
    % EMGCLASIF  Toda la lógica de clasificación EMG en UN archivo (métodos estáticos).
    %   Clasificadores: 'mindist' (mínima distancia) | 'bayes' (gaussiano) | 'knn'.
    %
    %   EMGClasif.clasificar(sen, modelo, cfg, tablaReal)  informe offline (botón Classify)
    %   EMGClasif.crearPredictor(modelo, cfg)              @(seg) 'movimiento' para grabar en vivo
    %   EMGClasif.cargarModelo(ruta)                       lee y valida un modelo .mat
    %   EMGClasif.entrenar(tipo, rutaDataset)              entrena 'mindist', 'bayes' o 'knn'
    %   EMGClasif.cargarEtiquetas(raiz)                    CSV de ventanas -> containers.Map
    %   EMGClasif.extraerLote / caracteristicasVentana / predecir / normalizar / visible

    methods (Static)

        % ------------------------------------------------------------------
        function n = nCaracteristicas()
            % 16 = 8 por canal: [RMS MAV WL ZC | MNF MDF PF BPR] canal A + lo mismo del canal B.
            n = 16;
        end

        function F = extraerLote(A, B, L, H)
            % Características de TODAS las ventanas a la vez (sin bucle por ventana).
            %   A,B canales completos (N x 1) a la Fs del sistema (2 kHz); L largo de ventana; H salto.
            %   Cada ventana se baja a 1 kHz (FIR pasa-bajas + decimación) ANTES de extraer características.
            %   F: nVentanas x 16  =  [RMS MAV WL ZC MNF MDF PF BPR]_A  [RMS MAV WL ZC MNF MDF PF BPR]_B
            if nargin < 3, L = 400; end
            if nargin < 4, H = 200; end
            A = double(A(:));  B = double(B(:));
            nv = floor((numel(A) - L) / H) + 1;
            if nv < 1, F = zeros(0, EMGClasif.nCaracteristicas()); return; end
            idx = (0:H:(nv-1)*H)' + (1:L);               % nv x L
            F = [featCanal(reshape(A(idx(:)), nv, L)), featCanal(reshape(B(idx(:)), nv, L))];
        end

        function f = caracteristicasVentana(seg)
            % Una ventana 400 x 2 (a 2 kHz) -> 1 x 16 (tiempo real). Reemplaza a extraerCaracteristicasVentanaEMG.
            seg = double(seg);
            if size(seg,2) ~= 2,   error('La ventana debe contener exactamente dos canales.'); end
            if size(seg,1) ~= 400, error('La ventana debe contener 400 muestras (200 ms a 2000 Hz).'); end
            if any(~isfinite(seg(:))), error('La ventana contiene valores no finitos.'); end
            f = EMGClasif.extraerLote(seg(:,1), seg(:,2), 400, 400);
        end

        % ------------------------------------------------------------------
        function e = normalizar(e)
            % Id interno ASCII: "puño" -> "Puno", "extensión" -> "Extension". Vectorizado.
            e = lower(strtrim(string(e)));
            originales = ["ñ", "á", "é", "í", "ó", "ú"];
            reemplazos = ["n", "a", "e", "i", "o", "u"];
            for k = 1:numel(originales)
                e = replace(e, originales(k), reemplazos(k));
            end
            noVacias = strlength(e) > 0;
            e(noVacias) = upper(extractBefore(e(noVacias), 2)) + ...
                extractAfter(e(noVacias), 1);
        end

        function v = visible(e)
            % Nombre para la UI ("Puno" -> "Puño").
            v = string(e);
            v(v == "Puno") = "Puño";
        end

        % ------------------------------------------------------------------
        function [idx, puntaje] = predecir(modelo, F, cfg)
            % Clasifica N ventanas de una vez. F: N x 16 características crudas.
            %   idx: N x 1 (posición en modelo.clases)   puntaje: N x K (menor = mejor)
            if nargin < 3 || isempty(cfg), cfg = struct(); end
            Z = (F - modelo.mu) ./ modelo.sigma;
            switch modelo.tipo
                case 'mindist'
                    puntaje = distancias(Z, modelo.centroides, valor(cfg, 'distancia', 'euclidean'));
                    puntaje(~isfinite(puntaje)) = Inf;
                case 'bayes'
                    puntaje = puntajeBayes(Z, modelo);
                case 'knn'
                    puntaje = puntajeKnn(Z, modelo, valor(cfg, 'distancia', 'euclidean'), valor(cfg, 'k', 5));
                otherwise
                    error('Tipo de modelo "%s" no soportado.', modelo.tipo);
            end
            [~, idx] = min(puntaje, [], 2);
        end

        function tf = usaVad(modelo)
            % true si el modelo NO tiene clase de reposo/silencio: entonces la actividad la decide el VAD
            % (vadEMG) y el clasificador solo distingue entre palabras/movimientos activos.
            tf = ~any(ismember(string(modelo.clases(:)), ["Reposo", "Silence"]));
        end

        function F = normalizarAmplitud(F, piso)
            % Amplitud RELATIVA al ruido de fondo de la grabación: log(RMS/piso), log(MAV/piso), log(WL/piso)
            % por canal (columnas 1-3 y 9-11). Quita las diferencias de ganancia/electrodo entre sujetos y
            % sesiones. "piso" (1 x 2) sale de vadIniciar. ZC y las 4 espectrales no se tocan.
            idx = {1:3, 9:11};
            for c = 1:2
                F(:, idx{c}) = log(max(F(:, idx{c}), 1e-12) ./ piso(c));
            end
        end

        function [mov, st, acc] = pasoEnVivo(modelo, cfg, seg, st, acc)
            % Un paso de tiempo real para modelos sin clase de silencio.
            %   seg: 400 x 2 (ventana de 200 ms)   st: estado del VAD
            %   acc: 2 x K  (fila 1 = suma de puntajes por clase, fila 2 = votos duros) de la palabra en curso.
            %   Voto BLANDO: se suman los puntajes de todas las ventanas activas y gana el menor total
            %   (en Bayes equivale a sumar log-verosimilitudes). Costo: 1 predicción por ventana activa.
            f = EMGClasif.caracteristicasVentana(seg);              % 1 x 16 (crudas)
            antes = st.activo;
            [act, st] = vadEMG(f([1 9]), st);
            if ~st.listo, mov = "Calibrando"; return; end
            if act
                if ~antes, acc(:) = 0; end                          % nueva palabra
                if isfield(modelo, 'normAmp') && modelo.normAmp
                    f = EMGClasif.normalizarAmplitud(f, st.piso);
                end
                [idx, p] = EMGClasif.predecir(modelo, f, cfg);
                p = min(p, 1e6);  p(isnan(p)) = 1e6;
                acc(1, :)   = acc(1, :) + p;
                acc(2, idx) = acc(2, idx) + 1;
            end
            if sum(acc(2, :)) > 0
                [~, ib] = min(acc(1, :));
                clases = string(modelo.clases(:));
                mov = clases(ib);
            else
                mov = "Silence";
            end
        end

        function f = crearPredictor(modelo, cfg)
            % Handle @(seg) 'Movimiento' para la grabación en vivo (cfg = cfg.clasificador).
            nombres = EMGClasif.visible(modelo.clases(:));
            f = @(seg) char(nombres(EMGClasif.predecir(modelo, EMGClasif.caracteristicasVentana(seg), cfg)));
        end

        % ------------------------------------------------------------------
        function M = cargarModelo(ruta)
            % Lee y valida un modelo (variable "modeloFinal") de cualquier tipo.
            v = whos('-file', ruta);
            if ~any(strcmp({v.name}, 'modeloFinal'))
                error('El archivo no contiene la variable modeloFinal.');
            end
            S = load(ruta, 'modeloFinal');
            M = S.modeloFinal;
            if ~isfield(M, 'tipo'), M.tipo = 'mindist'; end
            M.tipo = char(lower(string(M.tipo)));

            chk(all(isfield(M, {'mu', 'sigma', 'clases'})), 'El modelo tiene campos incompletos.');
            nF = EMGClasif.nCaracteristicas();
            chk(numel(M.mu) == nF && numel(M.sigma) == nF, ...
                sprintf('El modelo debe tener %d características (reentrena con el dataset nuevo).', nF));
            chk(all(isfinite(M.mu(:))) && all(isfinite(M.sigma(:))) && all(M.sigma(:) > 0), ...
                'El modelo contiene parámetros inválidos.');
            M.mu = M.mu(:)';  M.sigma = M.sigma(:)';
            M.clases = EMGClasif.normalizar(M.clases(:));
            K = numel(M.clases);

            switch M.tipo
                case 'mindist'
                    chk(isfield(M, 'centroides') && isequal(size(M.centroides), [K nF]) ...
                        && all(isfinite(M.centroides(:))), 'Los centroides no coinciden con las clases.');
                case 'bayes'
                    chk(all(isfield(M, {'medias', 'R', 'logdet', 'logPrior'})) ...
                        && isequal(size(M.medias), [K nF]), 'Modelo Bayes incompleto.');
                case 'knn'
                    chk(all(isfield(M, {'Zent', 'yent'})) && size(M.Zent, 2) == nF ...
                        && numel(M.yent) == size(M.Zent, 1), 'Modelo kNN incompleto.');
                otherwise
                    error('Tipo de modelo "%s" no soportado.', M.tipo);
            end
        end

        function M = entrenar(tipo, rutaDataset)
            % Entrena 'mindist', 'bayes' o 'knn' con Dataset_Caracteristicas_EMG.mat (X, Y, esTrain).
            % Los tres usan el mismo z-score (media/desviación del entrenamiento).
            % En 'mindist' la distancia (euclidean/cityblock/cosine) se elige al clasificar:
            % los centroides son los mismos para las tres.
            S = load(rutaDataset, 'Dataset_Caracteristicas_EMG');
            D = S.Dataset_Caracteristicas_EMG;
            X  = double(D.X);
            Y  = EMGClasif.normalizar(string(D.Y(:)));
            tr = logical(D.esTrain(:));

            clases = unique(Y);                         % alfabético: Extension Flexion Puno Reposo
            [~, yi] = ismember(Y, clases);
            mu = mean(X(tr,:), 1);
            sg = std(X(tr,:), 0, 1);  sg(sg <= 0) = 1;
            Z  = (X(tr,:) - mu) ./ sg;
            yt = yi(tr);
            K  = numel(clases);
            nF = EMGClasif.nCaracteristicas();
            if size(X, 2) ~= nF
                error('El dataset tiene %d características y el sistema usa %d. Regenéralo con generarDatasetCaracteristicas.', size(X, 2), nF);
            end

            M = struct('tipo', tipo, 'mu', mu, 'sigma', sg, 'clases', clases, ...
                'Fs', 2000, 'FsCaracteristicas', 1000, 'nCaracteristicas', nF, 'ventanaMuestras', 400, 'saltoMuestras', 200, ...
                'fechaEntrenamiento', char(datetime('now')));
            M.normAmp = isfield(D, 'normAmp') && logical(D.normAmp);   % features con amplitud relativa
            try M.participantesPrueba = unique(string(D.sujeto(logical(D.esPrueba(:))))); catch, end

            switch tipo
                case 'bayes'
                    M.medias = zeros(K, nF);  M.R = zeros(nF, nF, K);
                    M.logdet = zeros(K, 1);  M.logPrior = zeros(K, 1);
                    for c = 1:K
                        Zc = Z(yt == c, :);
                        M.medias(c,:)  = mean(Zc, 1);
                        Sc = cov(Zc) + 1e-3 * eye(nF);   % regularización
                        M.R(:,:,c)     = chol(Sc);
                        M.logdet(c)    = 2 * sum(log(diag(M.R(:,:,c))));
                        M.logPrior(c)  = log(size(Zc, 1) / size(Z, 1));
                    end
                case 'knn'
                    M.Zent = Z;  M.yent = yt;           % k y distancia se eligen al clasificar
                case 'mindist'
                    M.centroides = zeros(K, nF);         % centroide de cada clase en espacio z-score
                    for c = 1:K
                        M.centroides(c,:) = mean(Z(yt == c, :), 1);
                    end
                otherwise
                    error('entrenar solo admite "mindist", "bayes" o "knn".');
            end
        end

        function tabla = cargarEtiquetas(raiz)
            % Ventanas_Etiquetadas_EMG.csv -> containers.Map (participante -> etiquetas por ventana).
            % Devuelve [] si el CSV no existe.
            tabla = [];
            cand = {fullfile(raiz, 'datasets', 'procesados', 'Ventanas_Etiquetadas_EMG.csv'), ...
                fullfile(raiz, 'datasets', 'Ventanas_Etiquetadas_EMG.csv'), ...
                fullfile(raiz, 'Ventanas_Etiquetadas_EMG.csv')};
            k = find(cellfun(@isfile, cand), 1);
            if isempty(k), return; end
            T = readtable(cand{k}, 'TextType', 'string');
            T = sortrows(T, {'Participante', 'NumeroVentana'});
            [ids, ~, g] = unique(T.Participante, 'stable');
            tabla = containers.Map('KeyType', 'char', 'ValueType', 'any');
            et = EMGClasif.normalizar(T.Etiqueta);
            for i = 1:numel(ids)
                tabla(char(ids(i))) = et(g == i);
            end
        end

        % ------------------------------------------------------------------
        function R = clasificar(sen, modelo, cfg, tablaReal)
            % Clasificación offline de parejas de canales (A,B) -> informe completo.
            %   sen: struct array de señales en parejas consecutivas [A B A B ...]
            %   cfg: struct(tipo, distancia, k)    tablaReal: salida de cargarEtiquetas ([] si no hay)
            % Etiqueta real por ventana: 1) "CSV" 2) "global" (meta.movimiento) 3) sin etiqueta.
            % "Transicion" se excluye (no es clase del modelo).
            if nargin < 4, tablaReal = []; end
            K = constantesEMG();
            L = round(K.ventanaSeg * K.fs);
            H = max(1, round(L * (1 - K.solapePct / 100)));

            if isempty(modelo), error('Primero debes cargar el modelo.'); end
            if ~strcmp(cfg.tipo, modelo.tipo), error('El modelo cargado es "%s", no "%s".', modelo.tipo, cfg.tipo); end
            if isempty(sen) || mod(numel(sen), 2) ~= 0
                error('Selecciona parejas de canales (A y B) de cada participante.');
            end
            if ismember(cfg.tipo, {'mindist', 'knn'}) && (~isfield(cfg, 'distancia') || isempty(cfg.distancia))
                cfg.distancia = 'euclidean';
            end
            if strcmp(cfg.tipo, 'knn') && (~isfield(cfg, 'k') || isempty(cfg.k)), cfg.k = 5; end

            nP = numel(sen) / 2;
            clases = string(modelo.clases(:));
            F = cell(nP, 1);  real = cell(nP, 1);  actC = cell(nP, 1);
            usaVad = EMGClasif.usaVad(modelo);
            nombres = strings(nP, 1);  ids = strings(nP, 1);  fuentes = strings(nP, 1);  nv = zeros(nP, 1);

            for p = 1:nP                                  % 1) características (vectorizado por participante)
                a = sen(2*p-1);  b = sen(2*p);
                if abs(a.fs - K.fs) > 0.5 || abs(b.fs - K.fs) > 0.5
                    error('Participante %d: Fs distinta de %g Hz (remuestrea al importar).', p, K.fs);
                end
                if numel(a.x) ~= numel(b.x), error('Participante %d: canales de distinta longitud.', p); end
                F{p}  = EMGClasif.extraerLote(a.x, b.x, L, H);
                nv(p) = size(F{p}, 1);
                normAmp = isfield(modelo, 'normAmp') && modelo.normAmp;
                if usaVad || normAmp
                    r2  = F{p}(:, [1 9]);                 % RMS crudo de A y B por ventana
                    st0 = vadIniciar(r2);
                    actC{p} = vadEMG(r2, st0);            % ventanas con habla (mismo VAD que en vivo)
                    if normAmp, F{p} = EMGClasif.normalizarAmplitud(F{p}, st0.piso); end
                else
                    actC{p} = true(nv(p), 1);
                end
                [nombres(p), ids(p), real{p}, fuentes(p)] = etiquetasDelPar(a, p, nv(p), tablaReal, clases);
            end
            Fall = vertcat(F{:});
            if isempty(Fall), error('Las señales son más cortas que una ventana (%d muestras).', L); end

            tic;                                          % 2) una sola llamada para TODAS las ventanas
            [idx, puntaje] = EMGClasif.predecir(modelo, Fall, cfg);
            tPred = toc;
            pred  = clases(idx);
            realV = vertcat(real{:});


            % 3) Evaluacion de las predicciones
            realV = realV(:);
            pred  = pred(:);
            actAll = vertcat(actC{:});  actAll = actAll(:);
            if usaVad, pred(~actAll) = "Silence"; end   % lo inactivo lo decide el VAD, no el modelo
            ev = ismember(realV, clases) & actAll;       % solo se evalúan ventanas con actividad

            M = metricas(realV(ev), pred(ev), clases);

            % 4) Metricas por participante
            fin = cumsum(nv);
            ini = fin - nv + 1;

            nEv = zeros(nP, 1);
            ac = nan(nP, 1);

            for p = 1:nP
                r = ini(p):fin(p);
                e = ev(r);

                nEv(p) = sum(e);

                if nEv(p) > 0
                    ac(p) = 100 * mean(realV(r(e)) == pred(r(e)));
                end
            end

            % 5) Identificadores de participante por ventana
            idsVentana = repelem(ids(:), nv(:));
            idsVentana = idsVentana(:);

            % 6) Exito en participantes reservados para prueba
            accPrueba = NaN;
            nPrueba = 0;

            if isfield(modelo, 'participantesPrueba') && ...
                    ~isempty(modelo.participantesPrueba)

                esP = ismember(idsVentana, ...
                    string(modelo.participantesPrueba(:))) & ev;

                nPrueba = sum(esP);

                if nPrueba > 0
                    accPrueba = mean(realV(esP) == pred(esP));
                end
            end

            % 7) Construccion de vectores por ventana
            t0 = cell2mat(arrayfun(@(n) ...
                (0:n-1)' * H / K.fs, nv, 'UniformOutput', false));

            t0 = t0(:);

            participantesVentana = repelem(nombres(:), nv(:));
            participantesVentana = participantesVentana(:);

            puntajeMin = min(puntaje, [], 2);
            puntajeMin = puntajeMin(:);

            finVentana = t0 + L / K.fs;

            % 8) Verificacion de dimensiones
            nFilas = numel(pred);

            dimensiones = [ ...
                numel(participantesVentana), ...
                numel(t0), ...
                numel(finVentana), ...
                numel(realV), ...
                numel(pred), ...
                numel(puntajeMin)];

            if any(dimensiones ~= nFilas)
                error('EMGClasif:DimensionesTabla', ...
                    'Error de dimensiones. Predicciones: %d. Variables: %s', ...
                    nFilas, mat2str(dimensiones));
            end

            % 9) Construccion del resultado
            R.nombreClasificador = nombreClasificador(cfg);
            R.nombre = sprintf('%s %s', ...
                R.nombreClasificador, textoExito(M.exactitud));

            R.cfg = cfg;

            R.clases = clases;
            R.clasesVisibles = EMGClasif.visible(clases);

            R.C = M.C;
            R.exactitud = M.exactitud;
            R.precision = M.precision;
            R.recall = M.recall;
            R.f1 = M.f1;
            R.soporte = M.soporte;

            R.nVentanas = nFilas;
            R.nEvaluadas = M.n;
            R.nTransicion = sum(realV == "Transicion");
            R.usaVad = usaVad;  R.nActivas = nnz(actAll);
            R.nSinEtiqueta = sum(realV == "");

            R.exactitudPrueba = accPrueba;
            R.tPred = tPred;

            % Tabla por participante
            R.tablaParticipantes = table( ...
                nombres(:), nEv, round(ac, 1), ...
                'VariableNames', {'Participante', 'Ventanas', 'Exito'});

            % Tabla detallada por ventana
            R.tabla = table( ...
                participantesVentana, t0, finVentana, ...
                realV, pred, puntajeMin, ...
                'VariableNames', ...
                {'Participante', 'Inicio_s', 'Fin_s', 'Real', 'Pred', 'Puntaje'});

            R.lineasParticipantes = cellstr( ...
                compose("%s: %.0f%% (%d)", nombres, ac, nEv));


            % Una línea por grabación: voto BLANDO (suma de puntajes) entre las ventanas con actividad,
            % considerando solo clases que no sean reposo/silencio. El % es la parte de esas ventanas
            % cuya predicción individual coincide con la ganadora.
            R.lineasMovimientos = cell(nP, 1);
            inactivas = ["Reposo", "Silence"];
            cand = ~ismember(clases, inactivas);
            Pn = min(puntaje, 1e6);  Pn(isnan(Pn)) = 1e6;
            for p = 1:nP
                r = ini(p):fin(p);
                sel = ~ismember(pred(r), inactivas);              % ventanas con actividad
                if ~any(sel) || ~any(cand)
                    inact = pred(r);
                    if isempty(inact)
                        R.lineasMovimientos{p} = 'SIN VENTANAS';
                    else
                        [u, ~, gi] = unique(inact);
                        [~, im] = max(accumarray(gi, 1));
                        R.lineasMovimientos{p} = char(upper(EMGClasif.visible(u(im))));
                    end
                    continue;
                end
                idc = find(cand);
                sc  = sum(Pn(r(sel), idc), 1);
                ganadores = clases(idc(sc == min(sc)));
                if isscalar(ganadores)
                    pct = 100 * mean(pred(r(sel)) == ganadores);
                    R.lineasMovimientos{p} = sprintf('%s (%.1f%%)', ...
                        char(upper(EMGClasif.visible(ganadores))), pct);
                else
                    R.lineasMovimientos{p} = sprintf('AMBIGUO (%s)', ...
                        char(strjoin(upper(EMGClasif.visible(ganadores)), ' / ')));
                end
            end

            res = { ['Clasificador: ' R.nombreClasificador]
                sprintf('Participantes: %d | Ventanas: %d', nP, R.nVentanas)
                sprintf('Evaluadas: %d', M.n)
                ['Éxito global: ' textoExito(M.exactitud)] };
            if usaVad
                res{end+1} = sprintf('Ventanas con actividad (VAD): %d de %d', nnz(actAll), numel(actAll));
            end
            if nPrueba > 0
                res{end+1} = sprintf('Éxito (solo participantes de prueba): %.1f %% (%d)', 100 * accPrueba, nPrueba);
            end
            res = [res; { sprintf('Transición (excluidas): %d', R.nTransicion)
                sprintf('Sin etiqueta real: %d', R.nSinEtiqueta)

                sprintf(['Etiqueta real: programada %d | CSV %d | ' ...
                'global %d | ninguna %d'], ...
                sum(fuentes == "programada"), ...
                sum(fuentes == "CSV"), ...
                sum(fuentes == "global"), ...
                sum(fuentes == "sin etiqueta"))

                sprintf('Predicción: %.1f ms (%.1f µs/ventana)', 1e3 * tPred, 1e6 * tPred / R.nVentanas) }];
            if any(fuentes == "global")
                res{end+1} = 'AVISO: con etiqueta global el reposo cuenta como error; el % es una cota inferior.';
            end
            R.resumenTexto = res;
        end
    end
end

% ======================= funciones locales (solo visibles aquí) =======================
function f = featCanal(W)
% W: nv x L (2 kHz) -> nv x 8 = [RMS MAV WL ZC MNF MDF PF BPR] calculadas a 1 kHz.
Y = bajarA1kHz(W);
f = [sqrt(mean(Y.^2, 2)), mean(abs(Y), 2), sum(abs(diff(Y, 1, 2)), 2), ...
    sum(Y(:, 1:end-1) .* Y(:, 2:end) < 0, 2), featFrec(Y)];
end

function Y = bajarA1kHz(W)
% FIR pasa-bajas lineal (41 coef., corte 450 Hz) + decimación 2:1, por filas (cada fila = ventana).
% Se descartan las 40 primeras salidas (transitorio del FIR): 400 muestras -> 180 a 1 kHz.
% Es la MISMA operación en entrenamiento, informe offline y tiempo real, así que no hay desajuste.
persistent h
if isempty(h), h = fir1(40, 0.45); end
nh = numel(h);
Y = filter(h, 1, W, [], 2);
Y = Y(:, nh:2:end);
end

function f = featFrec(Y)
% Un solo FFT (256 puntos, Hann) por ventana -> 4 características espectrales baratas:
%   MNF  frecuencia media [Hz]            MDF  frecuencia mediana [Hz]
%   PF   frecuencia pico [Hz]             BPR  log10( P(20-120 Hz) / P(120-450 Hz) )
persistent w fr
n = size(Y, 2);  nfft = 256;
if isempty(w) || numel(w) ~= n
    w  = (0.5 - 0.5 * cos(2 * pi * (0:n-1) / (n-1)));     % 1 x n
    fr = (0:nfft/2) * 1000 / nfft;                         % 0..500 Hz
end
P   = abs(fft(Y .* w, nfft, 2)).^2;
P   = P(:, 1:nfft/2 + 1);
tot = sum(P, 2) + 1e-30;
mnf = (P * fr') ./ tot;
[~, im] = max(double(cumsum(P, 2) >= tot / 2), [], 2);   mdf = fr(im)';
[~, ip] = max(P, [], 2);                                 pf  = fr(ip)';
lo  = sum(P(:, fr >= 20  & fr < 120), 2);
hi  = sum(P(:, fr >= 120 & fr <= 450), 2);
bpr = log10((lo + 1e-30) ./ (hi + 1e-30));
f = [mnf, mdf, pf, bpr];
end

function D = distancias(Z, C, metrica)
switch lower(metrica)
    case 'euclidean'
        D = sqrt(max(sum(Z.^2, 2) + sum(C.^2, 2)' - 2 * (Z * C'), 0));
    case 'cityblock'
        D = zeros(size(Z,1), size(C,1));
        for j = 1:size(Z,2)
            D = D + abs(Z(:,j) - C(:,j)');
        end
    case 'cosine'
        Zn = Z ./ max(vecnorm(Z, 2, 2), eps);
        Cn = C ./ max(vecnorm(C, 2, 2), eps);
        D  = 1 - Zn * Cn';
    otherwise
        error('Distancia "%s" no válida. Use cityblock, euclidean o cosine.', metrica);
end
end

function P = puntajeBayes(Z, M)
% Gaussiana multivariada por clase: -log posterior (sin constantes). Sigma_k = R_k' * R_k.
K = numel(M.clases);
P = zeros(size(Z,1), K);
for c = 1:K
    d = (Z - M.medias(c,:)) / M.R(:,:,c);
    P(:,c) = 0.5 * (sum(d.^2, 2) + M.logdet(c)) - M.logPrior(c);
end
end

function P = puntajeKnn(Z, M, metrica, k)
% Votos de los k vecinos, por bloques de 500 ventanas (evita una matriz n x Ntrain enorme).
n = size(Z,1);  K = numel(M.clases);
P = zeros(n, K);
k = min(k, size(M.Zent, 1));
for a = 1:500:n
    b = min(a + 499, n);
    D = distancias(Z(a:b,:), M.Zent, metrica);
    [~, I] = mink(D, k, 2);
    Y = M.yent(I);
    for c = 1:K
        P(a:b, c) = -sum(Y == c, 2);
    end
end
end

function M = metricas(real, pred, clases)
% Matriz de confusión (filas = real, columnas = predicho) y métricas por clase.
K = numel(clases);
[~, ir] = ismember(string(real), clases);
[~, ip] = ismember(string(pred), clases);
ok = ir > 0 & ip > 0;
C  = accumarray([ir(ok) ip(ok)], 1, [K K]);
d  = diag(C);
sop = sum(C, 2);  np = sum(C, 1)';
rec = d ./ sop;   rec(sop == 0) = NaN;
pre = d ./ np;    pre(np  == 0) = NaN;
f1  = 2 * pre .* rec ./ (pre + rec);
n   = sum(C(:));
if n > 0, acc = sum(d) / n; else, acc = NaN; end
M = struct('C', C, 'n', n, 'exactitud', acc, 'precision', pre, 'recall', rec, 'f1', f1, 'soporte', sop);
end

function [nombre, id, real, fuente] = etiquetasDelPar(s, p, nv, tabla, clases)
% Etiqueta real por ventana. Orden: 1) programada (secuencia fija) si sus nombres pertenecen al modelo,
% 2) CSV, 3) global: meta.movimiento o meta.palabra (grabaciones del menú Dataset),
% 4) último recurso: el nombre de la señal/archivo contiene EXACTAMENTE una clase del modelo.
m = s.meta;  tieneMeta = isstruct(m);
nombre = "Participante " + p;
if tieneMeta && isfield(m, 'nombre') && ~isempty(m.nombre), nombre = string(m.nombre); end
id = nombre;  real = strings(nv, 1);  fuente = "sin etiqueta";

if tieneMeta && isfield(m, 'etiquetasReales') && numel(m.etiquetasReales) == nv
    er = EMGClasif.normalizar(m.etiquetasReales(:));
    if any(ismember(er, clases))
        real = er;  fuente = "programada";  return;
    end
end

if tieneMeta && all(isfield(m, {'archivo', 'par'})) && isa(tabla, 'containers.Map')
    [~, base] = fileparts(char(m.archivo));
    clave = sprintf('%s_P%02d', base, m.par);
    id = string(clave);
    if isKey(tabla, clave) && numel(tabla(clave)) == nv
        real = tabla(clave);  fuente = "CSV";  return;
    end
end

lab = "";
if tieneMeta && isfield(m, 'movimiento') && ~isempty(m.movimiento), lab = string(m.movimiento); end
if (lab == "" || strcmpi(strtrim(lab), "sin etiqueta")) && tieneMeta && isfield(m, 'palabra') && ~isempty(m.palabra)
    lab = string(m.palabra);
end
if lab ~= "" && ~strcmpi(strtrim(lab), "sin etiqueta")
    real(:) = EMGClasif.normalizar(lab);  fuente = "global";  return;
end

txt = lower(string(s.nombre));
if tieneMeta && isfield(m, 'archivo'), txt = txt + " " + lower(string(m.archivo)); end
hit = clases(contains(txt, lower(clases)));
if isscalar(hit)
    real(:) = hit;  fuente = "global";
end
end

function s = textoExito(acc)
if isnan(acc), s = 's/etq'; else, s = sprintf('%.1f%%', 100 * acc); end
end

% function s = abreviatura(cfg)
%     d = struct('euclidean', 'Euc', 'cityblock', 'Man', 'cosine', 'Cos');
%     switch cfg.tipo
%         case 'mindist', s = ['MD ' d.(cfg.distancia)];
%         case 'knn',     s = sprintf('kNN%d %s', cfg.k, d.(cfg.distancia));
%         otherwise,      s = 'Bayes';
%     end
% end

function v = valor(cfg, campo, def)
if isfield(cfg, campo) && ~isempty(cfg.(campo)), v = cfg.(campo); else, v = def; end
end

function chk(cond, msg)
if ~cond, error('%s', msg); end
end