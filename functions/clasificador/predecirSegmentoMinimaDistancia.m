function mov = predecirSegmentoMinimaDistancia(modelo,seg,metrica)

% Clasificacion mediante minima distancia

[mov,distancias,caracteristicas] = ...
    clasificadorMinimaDistancia(modelo,seg,metrica);

% Unificar nombre de la clase Puño
if strcmpi(strtrim(mov),'Puno')
    mov = 'Puño';
end

end
