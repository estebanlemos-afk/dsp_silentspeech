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

## Code changes from 14/12/26

### en el .mlapp:
 se añadio una funcion nueva
```
function refrescarHistorial(app)
    items = {};  n = 0;
    for k = numel(app.resultados):-1:1                 % el más reciente arriba
        for l = app.resultados{k}.lineasMovimientos(:)'
            n = n + 1;
            items{end+1} = sprintf('%d. %s', n, l{1}); %#ok<AGROW>
        end
    end
    app.ListaMov.Items = items;
end
```
borrada la linea en funcion volverAsenales
`app.ListaMov.Items = {};`
reemplazada la linea x por y en mostrarresultadoactivo
~~`app.ListaMov.Items = R.lineasMovimientos(:)';`~~ `refrescarHistorial(app);`
agregado en modoGrabacion (dentro del ese cuando tf es falso)
`refrescarHistorial(app);.`
agregado en delete_bttonpushed despues de refrescarlista(app)
`refrescarHistorial(app);`

---
reemplazada la linea x por y en record_btton
~~`cfg.modelo = ...`~~ `cfg.modelo = struct('predecir', EMGClasif.crearPredictor(modelo, cfg.clasificador), 'modelo', modelo);`

### cambiados de functions
* emgclasif
* ejecutaradquisicionEMG
* generardatasetpalabras
---
* vadIniciar
* vadEMG
* emgclasif
* ejecutaradquisicionEMG
* generardatasetpalabras
---
*  emgclasif
* ejecutaradquisicionEMG
* generardatasetpalabras


