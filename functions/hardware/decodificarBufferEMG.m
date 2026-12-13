function [X, resto] = decodificarBufferEMG(buf, nCh)
% DECODIFICARBUFFEREMG  Extrae tramas [0xAA][0x55][lo,hi]*nCh de un buffer de bytes.
%   X     : M x nCh con cuentas ADC (0..4095)
%   resto : bytes sin procesar (trama incompleta) para anteponer al siguiente bloque
%   Resincroniza solo: busca la cabecera y valida que los bytes altos sean <= 0x0F.
    L   = 2 + 2 * nCh;
    buf = double(buf(:));
    n   = numel(buf);
    X   = zeros(0, nCh);
    if n < L, resto = buf; return; end

    idx = find(buf(1:n-1) == 170 & buf(2:n) == 85);     % 0xAA 0x55
    idx = idx(idx + L - 1 <= n);                        % solo tramas completas
    if ~isempty(idx)
        ok = true(size(idx));
        for c = 1:nCh
            ok = ok & buf(idx + 3 + 2*(c-1)) <= 15;     % ADC 12 bits
        end
        idx = idx(ok);
    end
    if isempty(idx)
        resto = buf(max(1, n - L + 2):end);             % conserva una posible trama parcial
        return;
    end

    X = zeros(numel(idx), nCh);
    for c = 1:nCh
        X(:, c) = buf(idx + 2 + 2*(c-1)) + 256 * buf(idx + 3 + 2*(c-1));
    end
    resto = buf(idx(end) + L:end);
end
