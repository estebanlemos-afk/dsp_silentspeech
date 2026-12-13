function agregarMovimiento(lista, txt)
% AGREGARMOVIMIENTO  Añade "mov - indice" al final de la lista del panel derecho.
    items = lista.Items;
    items{end+1} = txt;
    lista.Items = items;
    try scroll(lista, 'bottom'); catch, end
end
