function actualizarBarraProgreso(b, t, total)
% ACTUALIZARBARRAPROGRESO  t y total en segundos.
    if isempty(b) || ~isvalid(b.panel), return; end
    frac = min(max(t / total, 0), 1);
    b.relleno.Position(3) = max(1, round(frac * (b.ancho - 2)));
    b.texto.Text = sprintf('%.1f / %.0f s', t, total);
end
