function generarDatasetCaracteristicas(raiz, nPrueba, reutilizarEtiquetas)
% GENERARDATASETCARACTERISTICAS  Recrea Dataset_Caracteristicas_EMG.mat y
% Ventanas_Etiquetadas_EMG.csv a partir de las grabaciones crudas
% (extension_f/m, flexion_f/m, puno_f/m .mat, cada una con el struct array "senales").
%
%   generarDatasetCaracteristicas(raiz, nPrueba, reutilizarEtiquetas)
%     raiz                carpeta del proyecto (donde esta rt_clasf_sys.mlapp). Def: se busca sola
%                         subiendo desde la carpeta de este archivo (no importa donde este)
%     nPrueba             participantes por archivo reservados para prueba. Def: 2
%     reutilizarEtiquetas true  -> si Ventanas_Etiquetadas_EMG.csv ya existe, los participantes
%                                  que aparezcan alli conservan su FraccionActiva original;
%                                  solo se detecta actividad en los que no estan (p. ej. puno_f).
%                         false -> se detecta actividad en todos. Def: true
%
%   Entradas : <raiz>/datasets/training/<archivo>.mat
%   Salidas  : <raiz>/datasets/procesados/Dataset_Caracteristicas_EMG.mat
%              <raiz>/datasets/procesados/Ventanas_Etiquetadas_EMG.csv
%
%   Pipeline (igual al de la app): ventanas de 400 muestras (200 ms) con salto de 200 (50 %),
%   sobre la senal limpia "x"; 16 caracteristicas = [RMS MAV WL ZC MNF MDF PF BPR] canal A + lo mismo del canal B
%   (EMGClasif.extraerLote). Las ventanas "Transicion" no entran al dataset.

    if nargin < 1 || isempty(raiz), raiz = buscarRaiz(fileparts(mfilename('fullpath'))); end
    if nargin < 2 || isempty(nPrueba), nPrueba = 2; end
    if nargin < 3 || isempty(reutilizarEtiquetas), reutilizarEtiquetas = true; end

    addpath(genpath(fullfile(raiz, 'functions')));
    K = constantesEMG();
    L = round(K.ventanaSeg * K.fs);                         % 400
    H = max(1, round(L * (1 - K.solapePct / 100)));         % 200

    dirRaw = fullfile(raiz, 'datasets', 'training');
    if ~isfolder(dirRaw), dirRaw = fullfile(raiz, 'datasets'); end
    dirOut = fullfile(raiz, 'datasets', 'procesados');
    fprintf('Proyecto : %s\nGrabaciones: %s\nSalida   : %s\n', raiz, dirRaw, dirOut);
    if ~isfolder(dirOut), mkdir(dirOut); end

    archivos = ["extension_f", "extension_m", "flexion_f", "flexion_m", "puno_f", "puno_m"];
    clases   = ["Extension",   "Extension",   "Flexion",   "Flexion",   "Puno",   "Puno"];

    % Etiquetas previas (para conservar la segmentacion original donde exista)
    previa = containers.Map('KeyType', 'char', 'ValueType', 'any');
    csvPrev = fullfile(dirOut, 'Ventanas_Etiquetadas_EMG.csv');
    if reutilizarEtiquetas && isfile(csvPrev)
        Tp = readtable(csvPrev, 'TextType', 'string');
        Tp = sortrows(Tp, {'Participante', 'NumeroVentana'});
        [ids, ~, g] = unique(Tp.Participante, 'stable');
        for i = 1:numel(ids), previa(char(ids(i))) = Tp.FraccionActiva(g == i); end
    end

    rng(1);                                                 % particion reproducible
    X = zeros(0, EMGClasif.nCaracteristicas());  Y = strings(0, 1);  sujeto = strings(0, 1);
    archivo = strings(0, 1);  esPrueba = false(0, 1);
    T = table();  nCSV = 0;  nDet = 0;

    for f = 1:numel(archivos)
        ruta = fullfile(dirRaw, archivos(f) + ".mat");
        if ~isfile(ruta), warning('No existe %s, se omite.', ruta); continue; end
        S = load(ruta, 'senales');
        sen = S.senales;
        nP = floor(numel(sen) / 2);
        prueba = randperm(nP, min(nPrueba, nP));

        for p = 1:nP
            a = sen(2*p - 1);  b = sen(2*p);
            if abs(a.fs - K.fs) > 0.5 || numel(a.x) ~= numel(b.x)
                error('%s, pareja %d: Fs o longitud distintas.', archivos(f), p);
            end
            xa = a.x;  xb = b.x;
            if isfield(a, 'cruda') && isfield(b, 'cruda') && ~isempty(a.cruda) && ~isempty(b.cruda)
                xa = filtroEMGFase0(a.cruda, K.fs);          % limpia de fase cero desde la cruda
                xb = filtroEMGFase0(b.cruda, K.fs);
            end
            F  = EMGClasif.extraerLote(xa, xb, L, H);       % nv x 16
            nv = size(F, 1);
            clave = sprintf('%s_P%02d', archivos(f), p);

            if isKey(previa, clave) && numel(previa(clave)) == nv
                frac = previa(clave);  nCSV = nCSV + 1;
            else
                frac = fraccionActiva(xa, xb, K.fs, nv, L, H);  nDet = nDet + 1;
            end
            frac = round(frac(:), 1);

            etq = repmat("Transicion", nv, 1);
            etq(frac <= 0.2) = "Reposo";
            etq(frac >= 0.8) = clases(f);

            ini = (0:nv-1)' * H / K.fs;
            T = [T; table(repmat(archivos(f) + ".mat", nv, 1), repmat(clases(f), nv, 1), ...
                repmat(string(clave), nv, 1), (1:nv)', ini, ini + L / K.fs, frac, etq, ...
                'VariableNames', {'Archivo','Clase','Participante','NumeroVentana', ...
                'Inicio_s','Fin_s','FraccionActiva','Etiqueta'})]; %#ok<AGROW>

            ok = etq ~= "Transicion";
            X        = [X; F(ok, :)];                                   %#ok<AGROW>
            Y        = [Y; etq(ok)];                                    %#ok<AGROW>
            sujeto   = [sujeto; repmat(string(clave), nnz(ok), 1)];     %#ok<AGROW>
            archivo  = [archivo; repmat(archivos(f) + ".mat", nnz(ok), 1)]; %#ok<AGROW>
            esPrueba = [esPrueba; repmat(ismember(p, prueba), nnz(ok), 1)]; %#ok<AGROW>
        end
    end

    Dataset_Caracteristicas_EMG = struct( ...
        'X', X, 'Y', Y, 'sujeto', sujeto, 'archivo', archivo, ...
        'esTrain', ~esPrueba, 'esPrueba', esPrueba, ...
        'featureNames', ["RMS_A","MAV_A","WL_A","ZC_A","MNF_A","MDF_A","PF_A","BPR_A", ...
        "RMS_B","MAV_B","WL_B","ZC_B","MNF_B","MDF_B","PF_B","BPR_B"]);

    % Copia de seguridad de lo anterior antes de sobrescribir
    sello = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
    for nom = ["Dataset_Caracteristicas_EMG.mat", "Ventanas_Etiquetadas_EMG.csv"]
        r = fullfile(dirOut, nom);
        if isfile(r), copyfile(r, fullfile(dirOut, sello + "_" + nom)); end
    end
    save(fullfile(dirOut, 'Dataset_Caracteristicas_EMG.mat'), 'Dataset_Caracteristicas_EMG');
    writetable(T, csvPrev);

    fprintf('\nVentanas totales: %d | en el dataset (sin Transicion): %d\n', height(T), size(X, 1));
    fprintf('Participantes: %d (fraccion activa: %d del CSV previo, %d detectados)\n', ...
        nCSV + nDet, nCSV, nDet);
    fprintf('Train: %d | Prueba: %d\n', nnz(~esPrueba), nnz(esPrueba));
    disp(groupsummary(table(Y), 'Y'));
    fprintf('Prueba: %s\n', strjoin(unique(sujeto(esPrueba))', ', '));
end

% ---------------------------------------------------------------------
function raiz = buscarRaiz(carpeta)
% Sube desde "carpeta" hasta hallar rt_clasf_sys.mlapp (o, si no, una carpeta con datasets/ y functions/).
    c = carpeta;
    while true
        if isfile(fullfile(c, 'rt_clasf_sys.mlapp')) || isfile(fullfile(c, 'rt_clasf_sys.m')) ...
                || (isfolder(fullfile(c, 'datasets')) && isfolder(fullfile(c, 'functions')))
            raiz = c;  return;
        end
        padre = fileparts(c);
        if strcmp(padre, c)
            error('No se encontro la raiz del proyecto subiendo desde %s. Pasala como primer argumento.', carpeta);
        end
        c = padre;
    end
end

function frac = fraccionActiva(a, b, fs, nv, L, H)
% Envolvente RMS en bins de 20 ms, suavizada con media movil de 3 bins; deteccion con
% histeresis por canal (A o B activo). Fraccion de bins activos dentro de cada ventana.
% Umbrales calibrados contra las etiquetas previas (~98 % de acuerdo).
    bin = round(0.02 * fs);                                 % 40 muestras
    nb  = floor(numel(a) / bin);
    act = false(nb, 1);
    for x = {a(:), b(:)}
        e = sqrt(mean(reshape(x{1}(1:nb*bin), bin, nb).^2, 1))';
        e = movmean(e, 3);
        base = prctile(e, 25);  ref = prctile(e, 99);
        act = act | histeresis(e, base + 0.14 * (ref - base), base + 0.03 * (ref - base));
    end
    bpv = round(L / bin);  bph = round(H / bin);            % 10 bins por ventana, salto 5
    frac = zeros(nv, 1);
    for i = 1:nv
        r = (i-1) * bph + (1:bpv);
        r = r(r <= nb);
        frac(i) = mean(act(r));
    end
end

function act = histeresis(e, on, off)
    act = false(size(e));  s = false;
    for i = 1:numel(e)
        if ~s && e(i) >= on
            s = true;
        elseif s && e(i) < off
            s = false;
        end
        act(i) = s;
    end
end