function normaliza(s) { return (s || '').replace(/\s+/g, ' ').trim().toLocaleLowerCase('es'); }

async function extraerActa(page, fase) {
  return await page.evaluate((fase) => {
    const clean = s =>
      (s || '').replace(/\s+/g, ' ').trim();

    function pseudoDigit(el, pseudo) {
      if (!el) return null;

      const content =
        getComputedStyle(el, pseudo).content;

      if (
        !content ||
        content === 'none' ||
        content === 'normal'
      ) {
        return null;
      }

      const limpio = content
        .replace(/^["']|["']$/g, '')
        .trim();

      return /^\d$/.test(limpio)
        ? Number(limpio)
        : null;
    }

    function digitFromScoreSide(root) {
      if (!root) return null;

      const todos = [
        root,
        ...root.querySelectorAll('*')
      ];

      for (const el of todos) {
        const before = pseudoDigit(el, '::before');
        if (before !== null) return before;

        const after = pseudoDigit(el, '::after');
        if (after !== null) return after;
      }

      for (const el of todos) {
        for (const cls of (el.classList || [])) {
          const m = /^fa-([0-9])$/.exec(cls);
          if (m) return Number(m[1]);
        }
      }

      const html = root.outerHTML || '';

      const simple =
        html.match(
          /content\s*:\s*["']([0-9])["']/i
        );

      if (simple) {
        return Number(simple[1]);
      }

      for (const el of todos) {
        const st = getComputedStyle(el);

        if (
          st.display === 'none' ||
          st.visibility === 'hidden'
        ) {
          continue;
        }

        for (const node of el.childNodes) {
          if (node.nodeType === Node.TEXT_NODE) {
            const t = clean(node.textContent);

            if (/^[0-9]$/.test(t)) {
              return Number(t);
            }
          }
        }
      }

      return null;
    }

    function scoreFromStrong(strong) {
      if (!strong) {
        return {
          local: null,
          visitante: null
        };
      }

      let lados = [];

      try {
        lados = Array.from(
          strong.querySelectorAll(
            ':scope > i.fa-solid'
          )
        );
      } catch {
        lados = Array.from(
          strong.children
        ).filter(
          el =>
            el.matches &&
            el.matches('i.fa-solid')
        );
      }

      if (lados.length >= 2) {
        return {
          local: digitFromScoreSide(lados[0]),
          visitante: digitFromScoreSide(lados[1])
        };
      }

      return {
        local: null,
        visitante: null
      };
    }

    function officialPlayerId(row) {
      const ids = new Set();
      for (const a of [row, ...row.querySelectorAll('a')]) {
        for (const attr of ['href', 'onclick']) {
          const value = a.getAttribute(attr) || '';
          if (!/NFG_EstadisticasJugador/i.test(value)) continue;
          const match = value.match(/[?&]jugador=(\d+)(?=[&'"\s)]|$)/i);
          if (match) ids.add(match[1]);
        }
      }
      return ids.size === 1 ? [...ids][0] : null;
    }

    function jugadores(block, titulo) {
      if (!block) return [];

      const h = Array.from(
        block.querySelectorAll('h5')
      ).find(
        x =>
          clean(x.textContent).toLowerCase() ===
          titulo.toLowerCase()
      );

      if (!h) return [];

      let table = h.nextElementSibling;

      while (
        table &&
        table.tagName !== 'TABLE'
      ) {
        table = table.nextElementSibling;
      }

      if (!table) return [];

      return Array.from(
        table.querySelectorAll('tbody tr')
      )
        .map(tr => {
          const tds =
            tr.querySelectorAll('td');

          return {
            futgal_id: officialPlayerId(tr),
            dorsal: clean(
              tds[0]?.textContent || ''
            ),
            jugador: clean(
              tds[1]?.textContent || ''
            )
          };
        })
        .filter(x => x.jugador);
    }

    function tarjetas(block) {
      if (!block) return [];

      const h = Array.from(
        block.querySelectorAll('h4')
      ).find(
        x =>
          clean(x.textContent)
            .toLowerCase() === 'tarjetas'
      );

      if (!h) return [];

      let table = h.nextElementSibling;

      while (
        table &&
        table.tagName !== 'TABLE'
      ) {
        table = table.nextElementSibling;
      }

      if (!table) return [];

      return Array.from(
        table.querySelectorAll('tbody tr')
      )
        .map(tr => {
          const img =
            tr.querySelector('img');

          const src =
            (
              img?.getAttribute('src') || ''
            ).toLowerCase();

          let tipo = 'desconocida';

          if (src.includes('amar')) {
            tipo = 'amarilla';
          } else if (src.includes('roj')) {
            tipo = 'roja';
          }

          const td =
            tr.querySelectorAll('td')[1];

          const minNode =
            td?.querySelector('.font-blue');

          return {
            tipo,
            minuto: clean(
              minNode?.textContent || ''
            ).replace(/^\(|\)$/g, ''),
            jugador: clean(
              (td?.textContent || '').replace(
                minNode?.textContent || '',
                ''
              )
            )
          };
        })
        .filter(x => x.jugador);
    }

    function cuerpoTecnico(block) {
      const salida = {};

      if (!block) return salida;

      for (
        const h of block.querySelectorAll(
          'h5.font_responsive'
        )
      ) {
        const texto = clean(h.textContent);

        if (
          /^DEL\.\s*Equipo:/i.test(texto)
        ) {
          salida.delegado = clean(
            texto.replace(
              /^DEL\.\s*Equipo:/i,
              ''
            )
          );
        } else if (/^DEL\.\s*Campo:/i.test(texto)) {
          salida.delegado_campo = clean(texto.replace(/^DEL\.\s*Campo:/i, ''));
        } else if (
          /^Entrenador:/i.test(texto)
        ) {
          salida.entrenador = clean(
            texto.replace(
              /^Entrenador:/i,
              ''
            )
          );
        }
      }

      return salida;
    }

    const cabecera = Array.from(
      document.querySelectorAll(
        'h5.font-grey-cascade'
      )
    )
      .map(x => clean(x.textContent))
      .find(
        x =>
          /Temporada\s+\d{4}-\d{4}/i.test(x)
      ) || '';

    const mc = cabecera.match(/Temporada\s+(\d{4}-\d{4}).*?(\d{2}-\d{2}-\d{4})\s+(\d{1,2}:\d{2})/i);
    const isCup = /VETERANOS COPA/i.test(document.body.innerText);
        const row =
      document.querySelector(
        '.row.nova_text'
      );

    const centro =
      row?.querySelector(
        '.col-sm-push-4'
      ) || null;

    const localBlock =
      row?.querySelector(
        '.col-sm-pull-4'
      ) || null;

    const columnas = row
      ? Array.from(row.children).filter(
          el =>
            el.classList?.contains(
              'col-sm-4'
            )
        )
      : [];

    const visitanteBlock =
      columnas.find(
        el =>
          el !== centro &&
          el !== localBlock
      ) || null;

    const local = clean(
      localBlock
        ?.querySelector(
          '.dashboard-stat.grey .number'
        )
        ?.textContent || ''
    );

    const visitante = clean(
      visitanteBlock
        ?.querySelector(
          '.dashboard-stat.grey .number'
        )
        ?.textContent || ''
    );

    const resultadoPrincipal =
      scoreFromStrong(
        centro?.querySelector(
          'h2.ntype strong'
        )
      );

    const stats = centro
      ? Array.from(
          centro.querySelectorAll(
            '.dashboard-stat'
          )
        )
      : [];

    const arbBlock = stats.find(
      x =>
        clean(
          x.querySelector('.number')
            ?.textContent
        ).toLowerCase() === 'árbitros'
    );

    let arbitro = '';

    if (arbBlock) {
      arbitro = clean(
        clean(
          arbBlock
            .querySelector('.desc')
            ?.textContent || ''
        ).replace(/^Árbitro/i, '')
      );
    }

    const goles = [];

    const golesBlock = stats.find(
      x =>
        clean(
          x.querySelector('.number')
            ?.textContent
        ).toLowerCase() === 'goles'
    );

    if (golesBlock) {
      for (
        const tr of golesBlock.querySelectorAll(
          'tbody tr'
        )
      ) {
        const tds =
          tr.querySelectorAll('td');

        if (tds.length < 2) continue;

        const marcadorRaw =
          scoreFromStrong(
            tds[0].querySelector('strong')
          );

        const minNode =
          tds[1].querySelector(
            '.font-blue'
          );

        const iconoGol =
          tds[0].querySelector('a.img');

        const tipoGol = clean(
          iconoGol
            ?.getAttribute('title') || ''
        );

        goles.push({
          marcador_raw: marcadorRaw,
          marcador: { ...marcadorRaw },
          minuto: clean(
            minNode?.textContent || ''
          ).replace(/^\(|\)$/g, ''),
          jugador: clean(
            (tds[1].textContent || '')
              .replace(
                minNode?.textContent || '',
                ''
              )
          ),
          tipo_gol: tipoGol || null,
          marcador_fuente: 'raw'
        });
      }
    }

    let estadio = '';
    let ciudad = '';

    if (centro) {
      estadio = clean(
        centro
          .querySelector(
            'a[href*="NFG_VisCampos"]'
          )
          ?.textContent || ''
      );

      const ciudadH = Array.from(
        centro.querySelectorAll('h4')
      ).find(
        x =>
          /^Ciudad:/i.test(
            clean(x.textContent)
          )
      );

      if (ciudadH) {
        ciudad = clean(
          ciudadH.textContent.replace(
            /^Ciudad:/i,
            ''
          )
        );
      }
    }

    function equipo(block, nombre) {
      return {
        nombre,
        titulares:
          jugadores(block, 'Titulares'),
        suplentes:
          jugadores(block, 'Suplentes'),
        cuerpo_tecnico:
          cuerpoTecnico(block),
        tarjetas:
          tarjetas(block)
      };
    }

    return {
      temporada: isCup ? mc?.[1] || null : null,
      jornada:
        mc && isCup ? fase : null,
      fecha: mc?.[2] || null,
      hora: mc?.[3] || null,

      local,
      visitante,

      resultado_principal_raw:
        resultadoPrincipal,

      resultado: {
        local: resultadoPrincipal.local,
        visitante:
          resultadoPrincipal.visitante,
        texto:
          resultadoPrincipal.local !== null &&
          resultadoPrincipal.visitante !== null
            ? `${resultadoPrincipal.local}-${resultadoPrincipal.visitante}`
            : null,
        fuente: 'marcador_principal'
      },

      arbitro,
      estadio,
      ciudad,
      goles,

      equipo_local:
        equipo(localBlock, local),

      equipo_visitante:
        equipo(
          visitanteBlock,
          visitante
        )
    };
  }, fase);
}

function repararActa(acta) {
  let prevLocal = 0;
  let prevVisitante = 0;
  let todoResuelto = true;

  const localPlayers = new Set(
    [
      ...acta.equipo_local.titulares,
      ...acta.equipo_local.suplentes
    ].map(x => normaliza(x.jugador))
  );

  const visitantePlayers = new Set(
    [
      ...acta.equipo_visitante.titulares,
      ...acta.equipo_visitante.suplentes
    ].map(x => normaliza(x.jugador))
  );

  for (const gol of acta.goles) {
    const rawL =
      gol.marcador_raw?.local;

    const rawV =
      gol.marcador_raw?.visitante;

    const candidatoL = {
      local: prevLocal + 1,
      visitante: prevVisitante
    };

    const candidatoV = {
      local: prevLocal,
      visitante: prevVisitante + 1
    };

    function coste(c) {
      let valor = 0;

      if (
        Number.isInteger(rawL) &&
        rawL !== c.local
      ) {
        valor++;
      }

      if (
        Number.isInteger(rawV) &&
        rawV !== c.visitante
      ) {
        valor++;
      }

      return valor;
    }

    const costeL = coste(candidatoL);
    const costeV = coste(candidatoV);

    let elegido = null;
    let fuente = null;

    // PRIORIDAD 1: el propio acta nos dice quién marcó.
    // Si el jugador pertenece inequívocamente a uno de los dos equipos,
    // ese dato manda sobre un marcador RAW ofuscado/corrupto.
    const jugador =
      normaliza(gol.jugador);

    const perteneceL =
      localPlayers.has(jugador);

    const perteneceV =
      visitantePlayers.has(jugador);

    const tipo =
      normaliza(gol.tipo_gol || '');

    const esPropia =
      tipo.includes('propia') ||
      tipo.includes('propio');

    if (
      perteneceL &&
      !perteneceV
    ) {
      elegido =
        esPropia
          ? candidatoV
          : candidatoL;

      const rawCoincide =
        rawL === elegido.local &&
        rawV === elegido.visitante;

      fuente =
        rawCoincide
          ? 'raw_y_jugador_coherentes'
          : (
              esPropia
                ? 'jugador_autogol_prioritario'
                : 'jugador_prioritario'
            );
    } else if (
      perteneceV &&
      !perteneceL
    ) {
      elegido =
        esPropia
          ? candidatoL
          : candidatoV;

      const rawCoincide =
        rawL === elegido.local &&
        rawV === elegido.visitante;

      fuente =
        rawCoincide
          ? 'raw_y_jugador_coherentes'
          : (
              esPropia
                ? 'jugador_autogol_prioritario'
                : 'jugador_prioritario'
            );
    } else {
      // PRIORIDAD 2: si no podemos identificar inequívocamente
      // el equipo del goleador, usamos el RAW como pista secundaria.
      if (costeL < costeV) {
        elegido = candidatoL;
        fuente =
          costeL === 0
            ? 'raw_coherente'
            : 'secuencia_corregida';
      } else if (costeV < costeL) {
        elegido = candidatoV;
        fuente =
          costeV === 0
            ? 'raw_coherente'
            : 'secuencia_corregida';
      }
    }

    if (!elegido) {
      todoResuelto = false;

      gol.marcador = {
        local: null,
        visitante: null
      };

      gol.marcador_fuente =
        'no_resuelto';

      continue;
    }

    gol.marcador = elegido;
    gol.marcador_fuente = fuente;

    prevLocal = elegido.local;
    prevVisitante =
      elegido.visitante;
  }

  if (
    acta.goles.length > 0 &&
    todoResuelto
  ) {
    const ultimo =
      acta.goles[
        acta.goles.length - 1
      ].marcador;

    acta.resultado = {
      local: ultimo.local,
      visitante: ultimo.visitante,
      texto:
        `${ultimo.local}-${ultimo.visitante}`,
      fuente:
        'secuencia_goles_validada'
    };
  } else if (
    acta.goles.length === 0 &&
    acta.temporada &&
    Number.isInteger(acta.jornada) &&
    acta.fecha &&
    acta.local &&
    acta.visitante
  ) {
    // Solo inferimos 0-0 si la página es realmente un ACTA válida.
    // Una respuesta vacía o rota de FUTGAL NO puede convertirse en 0-0.
    acta.resultado = {
      local: 0,
      visitante: 0,
      texto: '0-0',
      fuente: 'sin_goles'
    };
  } else if (
    Number.isInteger(
      acta.resultado_principal_raw?.local
    ) &&
    Number.isInteger(
      acta.resultado_principal_raw
        ?.visitante
    )
  ) {
    acta.resultado = {
      local:
        acta.resultado_principal_raw.local,
      visitante:
        acta.resultado_principal_raw
          .visitante,
      texto:
        `${acta.resultado_principal_raw.local}-` +
        `${acta.resultado_principal_raw.visitante}`,
      fuente:
        'marcador_principal'
    };
  }

  return acta;
}

function validarActa(acta) {
  const pruebas = [];
  const errores = [];

  function check(
    nombre,
    ok,
    obtenido
  ) {
    pruebas.push({
      prueba: nombre,
      ok: Boolean(ok),
      obtenido
    });

    if (!ok) errores.push(nombre);
  }

  check(
    'Temporada presente',
    Boolean(acta.temporada),
    acta.temporada
  );

  check(
    'Jornada presente',
    Number.isInteger(acta.jornada),
    acta.jornada
  );

  check(
    'Fecha presente',
    Boolean(acta.fecha),
    acta.fecha
  );

  check(
    'Hora presente',
    Boolean(acta.hora),
    acta.hora
  );

  check(
    'Equipo local presente',
    Boolean(acta.local),
    acta.local
  );

  check(
    'Equipo visitante presente',
    Boolean(acta.visitante),
    acta.visitante
  );

  check(
    'Resultado completo',
    Number.isInteger(
      acta.resultado?.local
    ) &&
      Number.isInteger(
        acta.resultado?.visitante
      ),
    acta.resultado?.texto
  );

  check(
    'Árbitro presente',
    Boolean(acta.arbitro),
    acta.arbitro
  );

  check(
    'Estadio presente',
    Boolean(acta.estadio),
    acta.estadio
  );

  check(
    'Titulares local razonables',
    acta.equipo_local.titulares.length >= 7 &&
      acta.equipo_local.titulares.length <= 11,
    acta.equipo_local.titulares.length
  );

  check(
    'Titulares visitante razonables',
    acta.equipo_visitante.titulares.length >= 7 &&
      acta.equipo_visitante.titulares.length <= 11,
    acta.equipo_visitante.titulares.length
  );

  const jugadoresLocal = new Set(
    [
      ...acta.equipo_local.titulares,
      ...acta.equipo_local.suplentes
    ].map(x => normaliza(x.jugador))
  );

  const jugadoresVisitante = new Set(
    [
      ...acta.equipo_visitante.titulares,
      ...acta.equipo_visitante.suplentes
    ].map(x => normaliza(x.jugador))
  );

  let prevL = 0;
  let prevV = 0;
  let secuenciaOk = true;
  let asignacionGoleadorOk = true;

  const detalleGoles = [];

  for (
    let i = 0;
    i < acta.goles.length;
    i++
  ) {
    const g = acta.goles[i];

    const L =
      g.marcador?.local;

    const V =
      g.marcador?.visitante;

    const enteros =
      Number.isInteger(L) &&
      Number.isInteger(V);

    const dL =
      enteros ? L - prevL : null;

    const dV =
      enteros ? V - prevV : null;

    const pasoOk =
      enteros &&
      (
        (
          dL === 1 &&
          dV === 0
        ) ||
        (
          dL === 0 &&
          dV === 1
        )
      );

    if (!pasoOk) {
      secuenciaOk = false;
    }

    const jugador =
      normaliza(g.jugador);

    const enLocal =
      jugadoresLocal.has(jugador);

    const enVisitante =
      jugadoresVisitante.has(jugador);

    const tipo =
      normaliza(g.tipo_gol || '');

    const autogol =
      tipo.includes('propia') ||
      tipo.includes('propio');

    let equipoEsperado = null;

    if (
      enLocal &&
      !enVisitante
    ) {
      equipoEsperado =
        autogol
          ? 'visitante'
          : 'local';
    } else if (
      enVisitante &&
      !enLocal
    ) {
      equipoEsperado =
        autogol
          ? 'local'
          : 'visitante';
    }

    const equipoMarcador =
      dL === 1 && dV === 0
        ? 'local'
        : dL === 0 && dV === 1
          ? 'visitante'
          : null;

    const goleadorOk =
      equipoEsperado === null ||
      equipoEsperado === equipoMarcador;

    if (!goleadorOk) {
      asignacionGoleadorOk = false;
    }

    detalleGoles.push({
      gol: i + 1,
      minuto: g.minuto,
      jugador: g.jugador,
      tipo_gol: g.tipo_gol,
      raw: g.marcador_raw,
      corregido: g.marcador,
      fuente: g.marcador_fuente,
      equipo_esperado:
        equipoEsperado,
      equipo_marcador:
        equipoMarcador,
      secuencia_ok:
        pasoOk,
      goleador_ok:
        goleadorOk
    });

    if (enteros) {
      prevL = L;
      prevV = V;
    }
  }

  check(
    'Secuencia de goles coherente',
    secuenciaOk,
    detalleGoles
  );

  check(
    'Goleadores asignados al equipo correcto',
    asignacionGoleadorOk,
    detalleGoles
  );

  if (
    acta.goles.length > 0
  ) {
    const ultimo =
      acta.goles[
        acta.goles.length - 1
      ].marcador;

    check(
      'Último marcador coincide con resultado',
      ultimo.local ===
        acta.resultado.local &&
      ultimo.visitante ===
        acta.resultado.visitante,
      {
        ultimoGol: ultimo,
        resultado:
          acta.resultado.texto
      }
    );
  } else {
    check(
      'Sin goles equivale a 0-0',
      acta.resultado.local === 0 &&
        acta.resultado.visitante === 0,
      acta.resultado.texto
    );
  }

  if (
    Number.isInteger(
      acta.resultado?.local
    ) &&
    Number.isInteger(
      acta.resultado?.visitante
    )
  ) {
    check(
      'Número de goles coincide con resultado',
      acta.goles.length ===
        (
          acta.resultado.local +
          acta.resultado.visitante
        ),
      {
        filasGol:
          acta.goles.length,
        totalMarcador:
          acta.resultado.local +
          acta.resultado.visitante
      }
    );
  }

  check(
    'Ningún marcador sin resolver',
    acta.goles.every(
      g =>
        Number.isInteger(
          g.marcador?.local
        ) &&
        Number.isInteger(
          g.marcador?.visitante
        )
    ),
    acta.goles.map(g => ({
      minuto: g.minuto,
      marcador: g.marcador,
      fuente:
        g.marcador_fuente
    }))
  );

  return {
    correcto:
      pruebas.every(p => p.ok),
    errores,
    pruebas
  };
}



module.exports={extraerActa,repararActa,validarActa};
