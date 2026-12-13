function mov = clasificarSegmento(modelo, seg, clasif) %#ok<INUSD>
% CLASIFICARSEGMENTO  Devuelve el movimiento detectado para un segmento (L x nCanales).
%   modelo : [] mientras no exista un clasificador entrenado, o struct con el campo
%            "predecir" = @(seg) 'nombre del movimiento'.
%   clasif : cfg.clasificador (tipo, distancia, k) para el entrenamiento futuro.
    if isempty(modelo) || ~isstruct(modelo) || ~isfield(modelo, 'predecir')
        mov = 'Sin modelo';
        return;
    end
    mov = char(modelo.predecir(seg));
end
