function ruta = guardarGrabacionDataset(sen, cfg)
% GUARDARGRABACIONDATASET  Guarda los 2 canales en un solo .mat (struct array "senales").
%   Nombre: <palabra>_<S01>_<aaaaMMdd_HHmmss>.mat
%   Es el mismo formato que usa el botón save, así que se puede reimportar con import
%   (la etiqueta que propone import es la palabra, porque va al inicio del nombre).
    if ~isfolder(cfg.carpeta), mkdir(cfg.carpeta); end
    senales = rmfield(sen, 'car'); %#ok<NASGU>
    palabra = regexprep(char(cfg.palabra), '\W', '_');
    sello   = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
    ruta    = fullfile(cfg.carpeta, sprintf('%s_%s_%s.mat', palabra, cfg.id, sello));
    save(ruta, 'senales');
end
