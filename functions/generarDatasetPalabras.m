function generarDatasetPalabras(raiz, fuente, detectarActividad, balancear, incluirSilencio)
% GENERARDATASETPALABRAS  Crea Dataset_Caracteristicas_EMG.mat (16 características por ventana)
% a partir de las grabaciones del menú Dataset de la app.
%
%   generarDatasetPalabras(raiz, fuente, detectarActividad, balancear, incluirSilencio)
%     raiz               carpeta del proyecto (se busca sola si se omite)
%     fuente             'private' (def.) -> <raiz>/datasets/private/...
%     detectarActividad  true (def.): en los archivos de una palabra, las ventanas sin actividad
%                        se etiquetan "Silence" y las de transición se descartan (igual que en el
%                        dataset de movimientos). false: todas las ventanas llevan la palabra del archivo.
%
%                        La actividad la decide vadEMG sobre el RMS de cada ventana (el mismo VAD de la app).
%     incluirSilencio    false (def.): NO hay clase "Silence"; solo entran ventanas activas de cada palabra
%                        y los archivos silence_* se omiten (el silencio lo resuelve el VAD en la app).
%                        true: se conserva la clase "Silence" como antes.
%     balancear          true (def.): en TRAIN ninguna clase supera 1.5 x la mediana de ventanas por clase
%                        (submuestreo aleatorio reproducible; típicamente recorta "Silence"). Test no se toca.
%
%   Entrada : <raiz>/datasets/<fuente>/<training|testing>/<m|f>/<palabra>_Sxx_aaaaMMdd_HHmmss.mat
%             (cada .mat tiene el struct array "senales" de 2 canales: A y B)
%   Salida  : <raiz>/datasets/procesados/palabras/Dataset_Caracteristicas_EMG.mat
%             (mismos campos que el dataset de movimientos: X, Y, sujeto, archivo, esTrain, esPrueba,
%              featureNames; más genero y palabra)
%
%   La partición train/test la define la carpeta (training / testing), no el azar.
%   Vector de 16 características: [RMS MAV WL ZC MNF MDF PF BPR] canal A + lo mismo del canal B.

    if nargin < 1 || isempty(raiz), raiz = buscarRaiz(fileparts(mfilename('fullpath'))); end
    if nargin < 2 || isempty(fuente), fuente = 'private'; end
    if nargin < 3 || isempty(detectarActividad), detectarActividad = true; end
    if nargin < 4 || isempty(balancear), balancear = true; end
    if nargin < 5 || isempty(incluirSilencio), incluirSilencio = false; end

    addpath(genpath(fullfile(raiz, 'functions')));
    K = constantesEMG();
    L = round(K.ventanaSeg * K.fs);                         % 400
    H = max(1, round(L * (1 - K.solapePct / 100)));         % 200
    SILENCIO = "Silence";

    base   = fullfile(raiz, 'datasets', fuente);
    dirOut = fullfile(raiz, 'datasets', 'procesados', 'palabras');
    if ~isfolder(base), error('No existe la carpeta %s.', base); end
    if ~isfolder(dirOut), mkdir(dirOut); end
    fprintf('Origen: %s\nSalida: %s\n', base, dirOut);

    splits  = struct('esPrueba', {false, true}, ...
                     'carpetas', {["training", "train"], ["testing", "test"]});
    generos = ["m", "f"];

    X = zeros(0, EMGClasif.nCaracteristicas());
    Y = strings(0, 1);  sujeto = strings(0, 1);  archivo = strings(0, 1);
    genero = strings(0, 1);  palabraArch = strings(0, 1);  esPrueba = false(0, 1);
    nArchivos = 0;

    for s = 1:numel(splits)
        for cs = splits(s).carpetas
            for g = generos
                d = fullfile(base, cs, g);
                if ~isfolder(d), continue; end
                lista = dir(fullfile(d, '*.mat'));
                for i = 1:numel(lista)
                    [~, nom] = fileparts(lista(i).name);
                    tok = regexp(nom, '^(.+)_(S\d+)_(\d{8})_(\d{6})$', 'tokens', 'once');
                    if isempty(tok)
                        warning('Nombre no reconocido (palabra_Sxx_fecha_hora), se omite: %s', lista(i).name);
                        continue;
                    end
                    palabra = EMGClasif.normalizar(string(tok{1}));
                    clave   = g + "_" + string(tok{2});                 % m_S01, f_S01 (evita choques)

                    sen = leerSenalesGuardadas(fullfile(d, lista(i).name));
                    if numel(sen) < 2
                        warning('%s no tiene 2 canales, se omite.', lista(i).name);  continue;
                    end
                    a = sen(1);  b = sen(2);
                    if abs(a.fs - K.fs) > 0.5 || numel(a.x) ~= numel(b.x)
                        warning('%s: Fs o longitud distintas, se omite.', lista(i).name);  continue;
                    end
                    xa = a.x;  xb = b.x;
                    if ~isempty(a.cruda) && ~isempty(b.cruda)
                        xa = filtroEMGFase0(a.cruda, K.fs);              % fase cero desde la cruda
                        xb = filtroEMGFase0(b.cruda, K.fs);
                    end

                    F  = EMGClasif.extraerLote(xa, xb, L, H);            % nv x 16
                    nv = size(F, 1);
                    if nv < 1, continue; end

                    r2  = F(:, [1 9]);                                       % RMS crudo de A y B
                    st0 = vadIniciar(r2);
                    act = vadEMG(r2, st0);                                   % ventanas con habla
                    F   = EMGClasif.normalizarAmplitud(F, st0.piso);         % amplitud relativa al ruido de fondo
                    if palabra == SILENCIO && ~incluirSilencio, continue; end
                    etq = repmat(palabra, nv, 1);
                    if detectarActividad
                        if palabra == SILENCIO
                            etq(:) = SILENCIO;
                        elseif incluirSilencio
                            etq(~act) = SILENCIO;
                        else
                            etq(~act) = "Transicion";                        % se descartan
                        end
                    end
                    ok = etq ~= "Transicion";

                    X           = [X; F(ok, :)];                                        %#ok<AGROW>
                    Y           = [Y; etq(ok)];                                         %#ok<AGROW>
                    sujeto      = [sujeto; repmat(clave, nnz(ok), 1)];                  %#ok<AGROW>
                    archivo     = [archivo; repmat(string(lista(i).name), nnz(ok), 1)]; %#ok<AGROW>
                    genero      = [genero; repmat(g, nnz(ok), 1)];                      %#ok<AGROW>
                    palabraArch = [palabraArch; repmat(palabra, nnz(ok), 1)];           %#ok<AGROW>
                    esPrueba    = [esPrueba; repmat(splits(s).esPrueba, nnz(ok), 1)];   %#ok<AGROW>
                    nArchivos   = nArchivos + 1;
                end
            end
        end
    end

    if isempty(X), error('No se encontró ninguna grabación válida en %s.', base); end

    if balancear
        rng(1);
        tr   = find(~esPrueba);
        cl   = unique(Y);
        cnt  = arrayfun(@(c) nnz(Y(tr) == c), cl);
        tope = ceil(1.5 * median(cnt));
        quitar = false(size(Y));
        for c = 1:numel(cl)
            idc = tr(Y(tr) == cl(c));
            if numel(idc) > tope
                quitar(idc(randperm(numel(idc), numel(idc) - tope))) = true;
            end
        end
        fprintf('Balanceo: tope %d ventanas/clase en train, se descartan %d.\n', tope, nnz(quitar));
        X(quitar, :) = [];  Y(quitar) = [];  sujeto(quitar) = [];  archivo(quitar) = [];
        genero(quitar) = [];  palabraArch(quitar) = [];  esPrueba(quitar) = [];
    end

    Dataset_Caracteristicas_EMG = struct( ...
        'X', X, 'Y', Y, 'sujeto', sujeto, 'archivo', archivo, ...
        'genero', genero, 'palabra', palabraArch, ...
        'esTrain', ~esPrueba, 'esPrueba', esPrueba, 'normAmp', true, ...
        'featureNames', ["RMS_A","MAV_A","WL_A","ZC_A","MNF_A","MDF_A","PF_A","BPR_A", ...
        "RMS_B","MAV_B","WL_B","ZC_B","MNF_B","MDF_B","PF_B","BPR_B"]); %#ok<NASGU>

    destino = fullfile(dirOut, 'Dataset_Caracteristicas_EMG.mat');
    if isfile(destino)
        sello = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
        copyfile(destino, fullfile(dirOut, sello + "_Dataset_Caracteristicas_EMG.mat"));
    end
    save(destino, 'Dataset_Caracteristicas_EMG');

    fprintf('\nArchivos usados: %d | ventanas: %d (train %d, test %d)\n', ...
        nArchivos, size(X, 1), nnz(~esPrueba), nnz(esPrueba));
    disp(groupsummary(table(Y, esPrueba), {'Y', 'esPrueba'}));
    cuentas = groupcounts(table(Y(~esPrueba)), 1);
    if height(cuentas) > 1 && max(cuentas.GroupCount) > 3 * min(cuentas.GroupCount)
        warning('Clases desbalanceadas en train (máx/mín > 3). Bayes y kNN se sesgan hacia las mayoritarias.');
    end
    fprintf('Guardado: %s\n', destino);
end

% ---------------------------------------------------------------------
function raiz = buscarRaiz(carpeta)
    c = carpeta;
    while true
        if isfile(fullfile(c, 'rt_clasf_sys.mlapp')) || isfile(fullfile(c, 'rt_clasf_sys.m')) ...
                || (isfolder(fullfile(c, 'datasets')) && isfolder(fullfile(c, 'functions')))
            raiz = c;  return;
        end
        padre = fileparts(c);
        if strcmp(padre, c)
            error('No se encontró la raíz del proyecto subiendo desde %s. Pásala como primer argumento.', carpeta);
        end
        c = padre;
    end
end