[possible datset]([Item - Surface EMG Dataset for Silent Speech Recognition - figshare - Figshare](https://figshare.com/articles/dataset/Surface_EMG_Dataset_for_Silent_Speech_Recognition/33335820#:~:text=The%20dataset%20contains%20recordings%20from%2020%20healthy,once%2C%20resulting%20in%20500%20trials%20per%20participant))

## ideas
- in the above page, suggest downsampling the signal in order to reduce computational requirements

>"A second-order Butterworth notch filter was applied to suppress power-line interference, followed by a second-order Butterworth band-pass filter from 20 to 210 Hz to remove low-frequency drift and retain the frequency range relevant to sEMG activity."


[facial muscles](https://www.fisioserv.com/musculos-faciales/)
## Electrodes placement
1. **Cigomático menor** y elevador del labio superior.
2. ~~**Depresor del ángulo de la boca**~~ (triangular de los labios) ~~y mentoniano~~
3. **Digástrico** (vientre anterior ~~o posterior, según la ubicación~~) y ~~milohioideo.~~
4. **Esternohioideo** y omohioideo.
5. **Masetero** 
6. **Buccinador** y depresor del ángulo de la boca.
7. **Elevador del labio superior**, elevador del ala de la nariz y del labio superior.
8. **Masetero**, especialmente su región posterior.
---
1. left cheek just above mouth
2. left corner of chin 
3. below chin back 3 cm 
4. throat 3 cm left from Adam’s apple 
5. mid-jaw right 
6. right cheek just below mouth 
7. right cheek 2 cm from nose 
8. back of right cheek, 4 cm in front of ear
---
removed electrodes
1) {4,5,7,8}
2) {3,5,7,8}
3) {2,5,7,8}
5, 7, and 8 less contribution to performance

## Code changes from 1/12/26
~~`377. commented app.barra = crearBarraProgreso(app.UIFigure, app.record_btton.Position)`~~

```
textocaracteristicas.m
function t = textoCaracteristicas(s)
    c = s.car;
    t = {
        sprintf('Fs: %g Hz', s.fs)
        sprintf('Muestras: %d', c.N)
        sprintf('Duración: %.3f s', c.duracion)
        sprintf('Mín: %.4g', c.min)
        sprintf('Máx: %.4g', c.max)
        sprintf('Media: %.4g', c.media)
        sprintf('RMS: %.4g', c.rms)
        sprintf('MAV: %.4g', c.mav)
        sprintf('WL: %.4g', c.wl)
        sprintf('ZC: %d', c.zc)
        sprintf('MNF: %.1f Hz', c.mnf)
        sprintf('MDF: %.1f Hz', c.mdf)
        sprintf('PF: %.1f Hz', c.pf)
    };
    m = s.meta;
    if isstruct(m) && isfield(m, 'palabra')            % grabación de dataset
        enc = {
            sprintf('Sujeto: %s | Canal: %s', m.sujeto, m.canal)
            sprintf('Palabra: %s', m.palabra)
            sprintf('Edad: %d | %s', m.edad, m.genero)
            sprintf('Grabación: %g s', m.duracion)
            '---'};
        t = [enc; t];
    elseif isstruct(m) && isfield(m, 'nombre')         % grabación con record
        enc = {
            sprintf('Sujeto: %s', m.nombre)
            sprintf('Edad: %d | %s', m.edad, m.genero)
            sprintf('Grabación: %g s', m.duracion)
            '---'};
        t = [enc; t];
    end
end
```

```
caracteristicasSenal.m
    if sum(P) > 0
        c.mnf = sum(f .* P) / sum(P);
        cp    = cumsum(P);
        c.mdf = f(find(cp >= cp(end)/2, 1));
        [~, ip] = max(P);   c.pf = f(ip);          % NUEVO
    else
        c.mnf = NaN;  c.mdf = NaN;  c.pf = NaN;    % añade c.pf
    end
```

```
dialogoGrabacion.m
etiq(gI, 1, 1, 'Sujeto (Nº)');
efNombre = uieditfield(gI, 'numeric', 'Limits', [1 99], 'RoundFractionalValues', 'on', ...
    'Value', 1, 'ValueDisplayFormat', 'S%02d', 'BackgroundColor', campo, 'FontColor', texto);
efNombre.Layout.Row = 1;  efNombre.Layout.Column = 2;

aceptar() 
nombre = strtrim(efNombre.Value); if isempty(nombre) ... end y pon `nombre = sprintf('S%02d', efNombre.Value);`. Así el campo `participante.nombre` sigue existiendo y el resto del código no se rompe.
```

```
added in constantesEMG.m 
k.palabras = ["silence","study","tree","open","down"]; % pon las tuyas, sin tildes

k.duracionPalabra = 3; % segundos por grabación
```

`rt_clasf_sys.mlapp:   properties (Access = private) agrega carpetaDataset (1,:) char = '' `
function DatasetMenuSelected(app, event)
    if app.grabando, return; end
    cfg = dialogoDataset(app.carpetaDataset);
    figure(app.UIFigure);
    if isempty(cfg), return; end
    volverASenales(app);
    modoGrabacion(app, true);
    err = [];
    try
        rec = ejecutarAdquisicionDataset(cfg, crearUiGrabacion(app));
    catch ME
        rec = [];  err = ME;
    end
    cfg.sp = [];                                   % libera el puerto
    if ~isvalid(app), return; end
    modoGrabacion(app, false);
    if ~isempty(err), uialert(app.UIFigure, err.message, 'Error de adquisición'); end
    if isempty(rec), reconstruirVisor(app); return; end
    n0 = numel(app.senales);
    agregarSenales(app, rec.limpia, rec.fs, rec.nombres, rec.cruda, rec.meta);
    try
        ruta = guardarGrabacionDataset(app.senales(n0+1:end), cfg);
        app.carpetaDataset = cfg.carpeta;          % se recuerda desde la primera grabación
        uialert(app.UIFigure, ['Guardado en: ' ruta], 'Guardado', 'Icon', 'success');
    catch ME
        uialert(app.UIFigure, ME.message, 'Error al guardar');
    end
end

agregados/modificados
* caracteristicasSenal.m
* constantesEMG.m
* construirVisor.m
* dialogoGrabacion.m
* ejecutarAdquisicionDataset.m
* ejecutarAdquisicionEMG.m
* EMGClasif.m
* filtroEMGFase0.m
* generarDatasetCaracteristicas.m
* procesarSenalImportada.m
* textoCaracteristicas.m

```
en rt_clasf_sys en import_bttonpushed:
if ~isempty(sg)
[~, base] = fileparts(f);
r = inputdlg('Movimiento de estas grabaciones (etiqueta):', 'Etiqueta', ...
[1 40], {strtok(base, '_')});
if isempty(r), return; end
mov = strtrim(r{1});
```

asdas