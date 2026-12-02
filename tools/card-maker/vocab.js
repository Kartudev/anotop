// GENERADO por tools/card-maker/build_vocab.py — no editar a mano.
window.ANOTOP_VOCAB = {
 "format": 1,
 "types": {
  "attack": "Ataque",
  "skill": "Habilidad",
  "power": "Poder"
 },
 "rarities": {
  "basic": "Básica",
  "common": "Común",
  "uncommon": "Poco común",
  "rare": "Rara",
  "special": "Especial"
 },
 "piles": {
  "hand": "Mano",
  "draw": "Mazo de robo",
  "discard": "Descarte"
 },
 "targets": {
  "chosen_enemy": "Enemigo elegido (el jugador elige al jugar la carta)",
  "random_enemy": "Enemigo aleatorio (un rival vivo del portador)",
  "all_enemies": "Todos los rivales del portador",
  "player": "El jugador",
  "self": "El portador (quien juega la carta / dueño del poder / enemigo que actúa)",
  "event_source": "Origen del evento que disparó el trigger",
  "event_target": "Objetivo del evento que disparó el trigger (o la unidad del evento)",
  "all": "Todas las unidades vivas"
 },
 "actions": {
  "damage": {
   "label": "Hacer daño",
   "description": "Daño a cada objetivo (Bloqueo lo absorbe). Con modifiers=true aplica Fuerza, Débil y Vulnerable y activa Querella.",
   "params": {
    "target": {
     "kind": "target",
     "label": "Objetivo",
     "default": "chosen_enemy"
    },
    "amount": {
     "kind": "value",
     "label": "Cantidad",
     "default": 6
    },
    "times": {
     "kind": "int",
     "label": "Veces",
     "default": 1,
     "optional": true
    },
    "modifiers": {
     "kind": "bool",
     "label": "Aplicar modificadores",
     "default": true,
     "optional": true
    }
   }
  },
  "block": {
   "label": "Ganar Bloqueo",
   "description": "Bloqueo que absorbe daño hasta el inicio del siguiente turno del portador. Con modifiers=true suma Cintura.",
   "params": {
    "target": {
     "kind": "target",
     "label": "Objetivo",
     "default": "self"
    },
    "amount": {
     "kind": "value",
     "label": "Cantidad",
     "default": 5
    },
    "modifiers": {
     "kind": "bool",
     "label": "Aplicar modificadores",
     "default": true,
     "optional": true
    }
   }
  },
  "heal": {
   "label": "Curar",
   "description": "Recupera vida (sin pasar del máximo).",
   "params": {
    "target": {
     "kind": "target",
     "label": "Objetivo",
     "default": "self"
    },
    "amount": {
     "kind": "value",
     "label": "Cantidad",
     "default": 5
    }
   }
  },
  "lose_hp": {
   "label": "Perder vida",
   "description": "Pierde vida directamente (ignora Bloqueo).",
   "params": {
    "target": {
     "kind": "target",
     "label": "Objetivo",
     "default": "self"
    },
    "amount": {
     "kind": "value",
     "label": "Cantidad",
     "default": 3
    }
   }
  },
  "draw": {
   "label": "Robar cartas",
   "description": "El jugador roba cartas.",
   "params": {
    "amount": {
     "kind": "value",
     "label": "Cantidad",
     "default": 1
    }
   }
  },
  "discard": {
   "label": "Descartar cartas",
   "description": "El jugador descarta cartas aleatorias de la mano.",
   "params": {
    "amount": {
     "kind": "value",
     "label": "Cantidad",
     "default": 1
    }
   }
  },
  "exhaust": {
   "label": "Agotar cartas",
   "description": "El jugador agota cartas aleatorias de la mano.",
   "params": {
    "amount": {
     "kind": "value",
     "label": "Cantidad",
     "default": 1
    }
   }
  },
  "gain_energy": {
   "label": "Ganar energía",
   "description": "El jugador gana energía este turno.",
   "params": {
    "amount": {
     "kind": "value",
     "label": "Cantidad",
     "default": 1
    }
   }
  },
  "lose_energy": {
   "label": "Perder energía",
   "description": "El jugador pierde energía este turno.",
   "params": {
    "amount": {
     "kind": "value",
     "label": "Cantidad",
     "default": 1
    }
   }
  },
  "apply_status": {
   "label": "Aplicar estado",
   "description": "Suma (o resta, si es negativo) stacks de un estado.",
   "params": {
    "target": {
     "kind": "target",
     "label": "Objetivo",
     "default": "chosen_enemy"
    },
    "status": {
     "kind": "status",
     "label": "Estado",
     "default": "vulnerable"
    },
    "amount": {
     "kind": "value",
     "label": "Stacks",
     "default": 1
    }
   }
  },
  "remove_status": {
   "label": "Quitar estado",
   "description": "Quita todos los stacks de un estado (o 'amount' stacks si se indica).",
   "params": {
    "target": {
     "kind": "target",
     "label": "Objetivo",
     "default": "self"
    },
    "status": {
     "kind": "status",
     "label": "Estado",
     "default": "vulnerable"
    },
    "amount": {
     "kind": "value",
     "label": "Stacks",
     "default": 0,
     "optional": true
    }
   }
  },
  "add_card": {
   "label": "Añadir carta",
   "description": "Crea copias de una carta en un montón del jugador.",
   "params": {
    "card": {
     "kind": "card",
     "label": "Carta",
     "default": "rueda_de_prensa"
    },
    "pile": {
     "kind": "pile",
     "label": "Montón",
     "default": "hand"
    },
    "amount": {
     "kind": "value",
     "label": "Copias",
     "default": 1,
     "optional": true
    },
    "upgraded": {
     "kind": "bool",
     "label": "Mejorada",
     "default": false,
     "optional": true
    }
   }
  },
  "upgrade": {
   "label": "Mejorar cartas",
   "description": "Mejora cartas aleatorias de la mano durante este combate (amount<=0: todas).",
   "params": {
    "amount": {
     "kind": "value",
     "label": "Cantidad",
     "default": 1
    }
   }
  },
  "summon": {
   "label": "Invocar enemigo",
   "description": "Añade un enemigo al combate (máx. 5 a la vez).",
   "params": {
    "enemy": {
     "kind": "enemy",
     "label": "Enemigo",
     "default": "troll"
    },
    "amount": {
     "kind": "value",
     "label": "Cantidad",
     "default": 1,
     "optional": true
    }
   }
  }
 },
 "events": {
  "combat_start": {
   "label": "Inicio del combate",
   "fields": {}
  },
  "combat_end": {
   "label": "Fin del combate",
   "fields": {
    "victory": "bool"
   }
  },
  "player_turn_start": {
   "label": "Inicio del turno del jugador",
   "fields": {
    "unit": "unit",
    "side": "text",
    "turn": "number"
   }
  },
  "player_turn_end": {
   "label": "Fin del turno del jugador",
   "fields": {
    "unit": "unit",
    "side": "text",
    "turn": "number"
   }
  },
  "enemy_turn_start": {
   "label": "Inicio del turno de un enemigo",
   "fields": {
    "unit": "unit",
    "side": "text",
    "turn": "number"
   }
  },
  "enemy_turn_end": {
   "label": "Fin del turno de un enemigo",
   "fields": {
    "unit": "unit",
    "side": "text",
    "turn": "number"
   }
  },
  "card_drawn": {
   "label": "Carta robada",
   "fields": {
    "card_id": "text",
    "card_type": "text",
    "cost": "number",
    "pile": "text",
    "from_pile": "text",
    "reason": "text"
   }
  },
  "card_discarded": {
   "label": "Carta descartada",
   "fields": {
    "card_id": "text",
    "card_type": "text",
    "cost": "number",
    "pile": "text",
    "from_pile": "text",
    "reason": "text"
   }
  },
  "card_exhausted": {
   "label": "Carta agotada",
   "fields": {
    "card_id": "text",
    "card_type": "text",
    "cost": "number",
    "pile": "text",
    "from_pile": "text",
    "reason": "text"
   }
  },
  "card_played": {
   "label": "Carta jugada",
   "fields": {
    "card_id": "text",
    "card_type": "text",
    "cost": "number",
    "target": "unit"
   }
  },
  "card_added": {
   "label": "Carta añadida a un montón",
   "fields": {
    "card_id": "text",
    "card_type": "text",
    "cost": "number",
    "pile": "text",
    "reason": "text"
   }
  },
  "card_upgraded": {
   "label": "Carta mejorada",
   "fields": {
    "card_id": "text",
    "card_type": "text",
    "cost": "number",
    "pile": "text"
   }
  },
  "deck_shuffled": {
   "label": "Se baraja el descarte en el mazo",
   "fields": {
    "amount": "number"
   }
  },
  "damage": {
   "label": "Daño (dado o recibido)",
   "fields": {
    "source": "unit",
    "target": "unit",
    "amount": "number",
    "blocked": "number",
    "hp_lost": "number",
    "fully_blocked": "bool",
    "lethal": "bool",
    "card_id": "text"
   }
  },
  "hp_lost": {
   "label": "Pérdida de vida (por daño o directa)",
   "fields": {
    "unit": "unit",
    "source": "unit",
    "amount": "number"
   }
  },
  "healed": {
   "label": "Curación",
   "fields": {
    "unit": "unit",
    "source": "unit",
    "amount": "number"
   }
  },
  "block_gained": {
   "label": "Bloqueo ganado",
   "fields": {
    "unit": "unit",
    "amount": "number",
    "total": "number"
   }
  },
  "block_lost": {
   "label": "Bloqueo perdido (absorbido o caducado)",
   "fields": {
    "unit": "unit",
    "amount": "number",
    "total": "number",
    "reason": "text"
   }
  },
  "energy_gained": {
   "label": "Energía ganada",
   "fields": {
    "amount": "number",
    "total": "number",
    "reason": "text"
   }
  },
  "energy_spent": {
   "label": "Energía gastada",
   "fields": {
    "amount": "number",
    "total": "number",
    "reason": "text"
   }
  },
  "status_applied": {
   "label": "Estado aplicado (pasa de 0 a algo)",
   "fields": {
    "unit": "unit",
    "source": "unit",
    "status": "text",
    "stacks_before": "number",
    "stacks": "number",
    "delta": "number"
   }
  },
  "status_changed": {
   "label": "Estado cambia de stacks (siempre)",
   "fields": {
    "unit": "unit",
    "source": "unit",
    "status": "text",
    "stacks_before": "number",
    "stacks": "number",
    "delta": "number"
   }
  },
  "status_removed": {
   "label": "Estado retirado (llega a 0)",
   "fields": {
    "unit": "unit",
    "source": "unit",
    "status": "text",
    "stacks_before": "number",
    "stacks": "number",
    "delta": "number"
   }
  },
  "unit_died": {
   "label": "Muere una unidad",
   "fields": {
    "unit": "unit",
    "source": "unit"
   }
  },
  "enemy_spawned": {
   "label": "Aparece/se invoca un enemigo",
   "fields": {
    "unit": "unit",
    "source": "unit"
   }
  },
  "intent_set": {
   "label": "Un enemigo anuncia intención",
   "fields": {
    "unit": "unit",
    "intent_kind": "text",
    "intent_name": "text",
    "amount": "number"
   }
  },
  "power_added": {
   "label": "Se activa un poder",
   "fields": {
    "unit": "unit",
    "card_id": "text"
   }
  },
  "power_triggered": {
   "label": "Se dispara un poder",
   "fields": {
    "unit": "unit",
    "card_id": "text"
   }
  }
 },
 "condition_ops": {
  "==": "es igual a",
  "!=": "es distinto de",
  ">": "mayor que",
  ">=": "mayor o igual que",
  "<": "menor que",
  "<=": "menor o igual que"
 },
 "unit_words": {
  "player": "el jugador",
  "enemy": "un enemigo",
  "owner": "el portador (dueño del poder)",
  "opponent": "un rival del portador"
 },
 "value_refs": {
  "event.<campo>": "Campo del evento (ver 'events'). Ej.: event.hp_lost, event.amount, event.card_type",
  "event.<unidad>.<stat>": "Stat de una unidad del evento. Ej.: event.target.hp",
  "owner.<stat>": "Stat del portador: hp, max_hp, missing_hp, hp_pct, block, status.<id>",
  "player.<stat>": "Stat del jugador",
  "combat.<x>": "turn, energy, hand, draw_pile, discard_pile, exhaust_pile, enemies_alive, cards_played_this_turn",
  "power.stacks": "Copias de este poder que tiene el portador"
 },
 "statuses": {
  "strength": {
   "name": "Fuerza",
   "kind": "buff",
   "decay": "none",
   "can_be_negative": true,
   "icon": "res://assets/icons/strength.png",
   "description": "Los ataques hacen X de daño adicional."
  },
  "dexterity": {
   "name": "Cintura",
   "kind": "buff",
   "decay": "none",
   "can_be_negative": true,
   "icon": "res://assets/icons/dexterity.png",
   "description": "Las cartas de Bloqueo dan X de Bloqueo adicional."
  },
  "vulnerable": {
   "name": "Vulnerable",
   "kind": "debuff",
   "decay": "turn_end",
   "can_be_negative": false,
   "icon": "res://assets/icons/vulnerable.png",
   "description": "Recibe un 50% más de daño de ataques. Dura X turnos."
  },
  "weak": {
   "name": "Débil",
   "kind": "debuff",
   "decay": "turn_end",
   "can_be_negative": false,
   "icon": "res://assets/icons/weak.png",
   "description": "Sus ataques hacen un 25% menos de daño. Dura X turnos."
  },
  "stunned": {
   "name": "Aturdido",
   "kind": "debuff",
   "decay": "on_skip",
   "can_be_negative": false,
   "icon": "res://assets/icons/stunned.png",
   "description": "Pierde su próximo turno (solo enemigos)."
  },
  "thorns": {
   "name": "Querella",
   "kind": "buff",
   "decay": "none",
   "can_be_negative": false,
   "icon": "res://assets/icons/thorns.png",
   "description": "Quien le ataque recibe X de daño."
  },
  "regen": {
   "name": "Baño de masas",
   "kind": "buff",
   "decay": "turn_end",
   "can_be_negative": false,
   "icon": "res://assets/icons/regen.png",
   "description": "Al final de su turno se cura X y pierde 1 stack."
  }
 },
 "characters": [
  {
   "id": "perro_farsez",
   "name": "Perro Farsez",
   "order": 1
  },
  {
   "id": "almendro_trunez_frijol",
   "name": "Almendro Truñez Frijol",
   "order": 2
  },
  {
   "id": "sanvago_abrahamscal",
   "name": "Sanvago Abrahamscal",
   "order": 3
  },
  {
   "id": "fumada_colgau",
   "name": "Fumada Colgau",
   "order": 4
  }
 ],
 "enemies": [
  {
   "id": "asesor",
   "name": "El Asesor"
  },
  {
   "id": "baron_de_los_pactos",
   "name": "El Barón de los Pactos"
  },
  {
   "id": "cacique",
   "name": "El Cacique Local"
  },
  {
   "id": "fontanero",
   "name": "El Fontanero"
  },
  {
   "id": "guru_demoscopico",
   "name": "El Gurú Demoscópico"
  },
  {
   "id": "inquilino",
   "name": "El Inquilino"
  },
  {
   "id": "tertuliano",
   "name": "El Tertuliano"
  },
  {
   "id": "influencer",
   "name": "La Influencer"
  },
  {
   "id": "troll",
   "name": "Troll de Internet"
  }
 ],
 "cards": [
  {
   "format": 1,
   "id": "bulo_viral",
   "name": "Bulo viral",
   "type": "attack",
   "cost": 1,
   "rarity": "common",
   "character": "any",
   "description": "Haces 4 de daño. Aplica 2 de Vulnerable.",
   "flavor": "Se desmiente en tres días. Tarde.",
   "exhaust": false,
   "effects": [
    {
     "action": "damage",
     "target": "chosen_enemy",
     "amount": 4
    },
    {
     "action": "apply_status",
     "target": "chosen_enemy",
     "status": "vulnerable",
     "amount": 2
    }
   ],
   "upgrade": {
    "description": "Haces 6 de daño. Aplica 3 de Vulnerable.",
    "effects": [
     {
      "action": "damage",
      "target": "chosen_enemy",
      "amount": 6
     },
     {
      "action": "apply_status",
      "target": "chosen_enemy",
      "status": "vulnerable",
      "amount": 3
     }
    ]
   }
  },
  {
   "format": 1,
   "id": "cordon_sanitario",
   "name": "Cordón sanitario",
   "type": "skill",
   "cost": 1,
   "rarity": "basic",
   "character": "any",
   "description": "Ganas 7 de Bloqueo.",
   "flavor": "Hasta que hagan falta sus votos.",
   "exhaust": false,
   "effects": [
    {
     "action": "block",
     "target": "self",
     "amount": 7
    }
   ],
   "upgrade": {
    "description": "Ganas 10 de Bloqueo.",
    "effects": [
     {
      "action": "block",
      "target": "self",
      "amount": 10
     }
    ]
   }
  },
  {
   "format": 1,
   "id": "cortina_de_humo",
   "name": "Cortina de humo",
   "type": "skill",
   "cost": 1,
   "rarity": "uncommon",
   "character": "any",
   "description": "Ganas 5 de Bloqueo. El enemigo queda Aturdido 1 turno.",
   "flavor": "¿Y si hablamos de otra cosa?",
   "exhaust": false,
   "effects": [
    {
     "action": "block",
     "target": "self",
     "amount": 5
    },
    {
     "action": "apply_status",
     "target": "chosen_enemy",
     "status": "stunned",
     "amount": 1
    }
   ],
   "upgrade": {
    "description": "Ganas 8 de Bloqueo. El enemigo queda Aturdido 1 turno.",
    "effects": [
     {
      "action": "block",
      "target": "self",
      "amount": 8
     },
     {
      "action": "apply_status",
      "target": "chosen_enemy",
      "status": "stunned",
      "amount": 1
     }
    ]
   }
  },
  {
   "format": 1,
   "id": "escudo_mediatico",
   "name": "Escudo mediático",
   "type": "skill",
   "cost": 2,
   "rarity": "common",
   "character": "any",
   "description": "Ganas 14 de Bloqueo.",
   "flavor": "Tres tertulianos afines valen más que un argumento.",
   "exhaust": false,
   "effects": [
    {
     "action": "block",
     "target": "self",
     "amount": 14
    }
   ],
   "upgrade": {
    "description": "Ganas 19 de Bloqueo.",
    "effects": [
     {
      "action": "block",
      "target": "self",
      "amount": 19
     }
    ]
   }
  },
  {
   "format": 1,
   "id": "hemeroteca",
   "name": "Hemeroteca",
   "type": "power",
   "cost": 1,
   "rarity": "uncommon",
   "character": "any",
   "description": "Al jugar un Ataque, ganas 2 de Bloqueo (3 veces por turno).",
   "flavor": "Todo lo que digas podrá ser usado en tu contra. Y a tu favor.",
   "exhaust": false,
   "effects": [],
   "triggers": [
    {
     "event": "card_played",
     "conditions": [
      {
       "left": "event.card_type",
       "op": "==",
       "right": "attack"
      }
     ],
     "limit_per_turn": 3,
     "effects": [
      {
       "action": "block",
       "target": "self",
       "amount": 2,
       "modifiers": false
      }
     ]
    }
   ],
   "upgrade": {
    "description": "Al jugar un Ataque, ganas 3 de Bloqueo (3 veces por turno).",
    "triggers": [
     {
      "event": "card_played",
      "conditions": [
       {
        "left": "event.card_type",
        "op": "==",
        "right": "attack"
       }
      ],
      "limit_per_turn": 3,
      "effects": [
       {
        "action": "block",
        "target": "self",
        "amount": 3,
        "modifiers": false
       }
      ]
     }
    ]
   }
  },
  {
   "format": 1,
   "id": "mocion_de_censura",
   "name": "Moción de censura",
   "type": "attack",
   "cost": 2,
   "rarity": "uncommon",
   "character": "any",
   "description": "Haces 16 de daño.",
   "flavor": "Con los votos justos. Y alguno prestado.",
   "exhaust": false,
   "effects": [
    {
     "action": "damage",
     "target": "chosen_enemy",
     "amount": 16
    }
   ],
   "upgrade": {
    "description": "Haces 22 de daño.",
    "effects": [
     {
      "action": "damage",
      "target": "chosen_enemy",
      "amount": 22
     }
    ]
   }
  },
  {
   "format": 1,
   "id": "pasar_la_pelota",
   "name": "Pasar la pelota",
   "type": "skill",
   "cost": 0,
   "rarity": "common",
   "character": "any",
   "description": "Robas 2 cartas.",
   "flavor": "Eso es competencia autonómica.",
   "exhaust": false,
   "effects": [
    {
     "action": "draw",
     "amount": 2
    }
   ],
   "upgrade": {
    "description": "Robas 3 cartas.",
    "effects": [
     {
      "action": "draw",
      "amount": 3
     }
    ]
   }
  },
  {
   "format": 1,
   "id": "puerta_giratoria",
   "name": "Puerta giratoria",
   "type": "skill",
   "cost": 0,
   "rarity": "uncommon",
   "character": "any",
   "description": "Ganas 2 de energía. Agotar.",
   "flavor": "Del escaño al consejo de administración.",
   "exhaust": true,
   "effects": [
    {
     "action": "gain_energy",
     "amount": 2
    }
   ],
   "upgrade": {
    "description": "Ganas 3 de energía. Agotar.",
    "effects": [
     {
      "action": "gain_energy",
      "amount": 3
     }
    ]
   }
  },
  {
   "format": 1,
   "id": "rueda_de_prensa",
   "name": "Rueda de prensa",
   "type": "attack",
   "cost": 1,
   "rarity": "basic",
   "character": "any",
   "description": "Haces 6 de daño.",
   "flavor": "Sin preguntas, por supuesto.",
   "exhaust": false,
   "effects": [
    {
     "action": "damage",
     "target": "chosen_enemy",
     "amount": 6
    }
   ],
   "upgrade": {
    "description": "Haces 9 de daño.",
    "effects": [
     {
      "action": "damage",
      "target": "chosen_enemy",
      "amount": 9
     }
    ]
   }
  },
  {
   "format": 1,
   "id": "tertulia_a_gritos",
   "name": "Tertulia a gritos",
   "type": "attack",
   "cost": 1,
   "rarity": "common",
   "character": "any",
   "description": "Haces 3 de daño 3 veces.",
   "flavor": "Nadie escucha, todos ganan.",
   "exhaust": false,
   "effects": [
    {
     "action": "damage",
     "target": "chosen_enemy",
     "amount": 3,
     "times": 3
    }
   ],
   "upgrade": {
    "description": "Haces 4 de daño 3 veces.",
    "effects": [
     {
      "action": "damage",
      "target": "chosen_enemy",
      "amount": 4,
      "times": 3
     }
    ]
   }
  },
  {
   "format": 1,
   "id": "victimismo",
   "name": "Victimismo",
   "type": "power",
   "cost": 1,
   "rarity": "uncommon",
   "character": "any",
   "description": "Al perder vida por daño, haces 4 de daño a un enemigo al azar.",
   "flavor": "Me atacan porque les molesto.",
   "exhaust": false,
   "effects": [],
   "triggers": [
    {
     "event": "damage",
     "conditions": [
      {
       "left": "event.target",
       "op": "==",
       "right": "owner"
      },
      {
       "left": "event.hp_lost",
       "op": ">",
       "right": 0
      }
     ],
     "effects": [
      {
       "action": "damage",
       "target": "random_enemy",
       "amount": 4,
       "modifiers": false
      }
     ]
    }
   ],
   "upgrade": {
    "cost": 0,
    "description": "Al perder vida por daño, haces 4 de daño a un enemigo al azar."
   }
  },
  {
   "format": 1,
   "id": "zasca_parlamentario",
   "name": "Zasca parlamentario",
   "type": "attack",
   "cost": 1,
   "rarity": "common",
   "character": "any",
   "description": "Haces 9 de daño.",
   "flavor": "Preparado desde hace tres semanas. Improvisado, dicen.",
   "exhaust": false,
   "effects": [
    {
     "action": "damage",
     "target": "chosen_enemy",
     "amount": 9
    }
   ],
   "upgrade": {
    "description": "Haces 12 de daño.",
    "effects": [
     {
      "action": "damage",
      "target": "chosen_enemy",
      "amount": 12
     }
    ]
   }
  }
 ],
 "font": {
  "line_height": 12,
  "glyphs": {
   "32": [
    1,
    1,
    3,
    11,
    4
   ],
   "33": [
    5,
    1,
    1,
    11,
    2
   ],
   "34": [
    7,
    1,
    3,
    11,
    4
   ],
   "35": [
    11,
    1,
    5,
    11,
    6
   ],
   "36": [
    17,
    1,
    5,
    11,
    6
   ],
   "37": [
    23,
    1,
    5,
    11,
    6
   ],
   "38": [
    29,
    1,
    5,
    11,
    6
   ],
   "39": [
    35,
    1,
    1,
    11,
    2
   ],
   "40": [
    37,
    1,
    2,
    11,
    3
   ],
   "41": [
    40,
    1,
    2,
    11,
    3
   ],
   "42": [
    43,
    1,
    5,
    11,
    6
   ],
   "43": [
    49,
    1,
    5,
    11,
    6
   ],
   "44": [
    55,
    1,
    2,
    11,
    3
   ],
   "45": [
    58,
    1,
    3,
    11,
    4
   ],
   "46": [
    62,
    1,
    1,
    11,
    2
   ],
   "47": [
    64,
    1,
    5,
    11,
    6
   ],
   "48": [
    70,
    1,
    5,
    11,
    6
   ],
   "49": [
    76,
    1,
    5,
    11,
    6
   ],
   "50": [
    82,
    1,
    5,
    11,
    6
   ],
   "51": [
    88,
    1,
    5,
    11,
    6
   ],
   "52": [
    94,
    1,
    5,
    11,
    6
   ],
   "53": [
    100,
    1,
    5,
    11,
    6
   ],
   "54": [
    106,
    1,
    5,
    11,
    6
   ],
   "55": [
    112,
    1,
    5,
    11,
    6
   ],
   "56": [
    118,
    1,
    5,
    11,
    6
   ],
   "57": [
    124,
    1,
    5,
    11,
    6
   ],
   "58": [
    130,
    1,
    1,
    11,
    2
   ],
   "59": [
    132,
    1,
    2,
    11,
    3
   ],
   "60": [
    135,
    1,
    4,
    11,
    5
   ],
   "61": [
    140,
    1,
    5,
    11,
    6
   ],
   "62": [
    146,
    1,
    4,
    11,
    5
   ],
   "63": [
    151,
    1,
    5,
    11,
    6
   ],
   "64": [
    157,
    1,
    5,
    11,
    6
   ],
   "65": [
    163,
    1,
    5,
    11,
    6
   ],
   "66": [
    169,
    1,
    5,
    11,
    6
   ],
   "67": [
    175,
    1,
    5,
    11,
    6
   ],
   "68": [
    181,
    1,
    5,
    11,
    6
   ],
   "69": [
    187,
    1,
    5,
    11,
    6
   ],
   "70": [
    193,
    1,
    5,
    11,
    6
   ],
   "71": [
    199,
    1,
    5,
    11,
    6
   ],
   "72": [
    205,
    1,
    5,
    11,
    6
   ],
   "73": [
    211,
    1,
    3,
    11,
    4
   ],
   "74": [
    215,
    1,
    5,
    11,
    6
   ],
   "75": [
    221,
    1,
    5,
    11,
    6
   ],
   "76": [
    227,
    1,
    5,
    11,
    6
   ],
   "77": [
    233,
    1,
    5,
    11,
    6
   ],
   "78": [
    239,
    1,
    5,
    11,
    6
   ],
   "79": [
    245,
    1,
    5,
    11,
    6
   ],
   "80": [
    1,
    13,
    5,
    11,
    6
   ],
   "81": [
    7,
    13,
    5,
    11,
    6
   ],
   "82": [
    13,
    13,
    5,
    11,
    6
   ],
   "83": [
    19,
    13,
    5,
    11,
    6
   ],
   "84": [
    25,
    13,
    5,
    11,
    6
   ],
   "85": [
    31,
    13,
    5,
    11,
    6
   ],
   "86": [
    37,
    13,
    5,
    11,
    6
   ],
   "87": [
    43,
    13,
    5,
    11,
    6
   ],
   "88": [
    49,
    13,
    5,
    11,
    6
   ],
   "89": [
    55,
    13,
    5,
    11,
    6
   ],
   "90": [
    61,
    13,
    5,
    11,
    6
   ],
   "91": [
    67,
    13,
    2,
    11,
    3
   ],
   "92": [
    70,
    13,
    5,
    11,
    6
   ],
   "93": [
    76,
    13,
    2,
    11,
    3
   ],
   "94": [
    79,
    13,
    5,
    11,
    6
   ],
   "95": [
    85,
    13,
    5,
    11,
    6
   ],
   "96": [
    91,
    13,
    2,
    11,
    3
   ],
   "97": [
    94,
    13,
    5,
    11,
    6
   ],
   "98": [
    100,
    13,
    5,
    11,
    6
   ],
   "99": [
    106,
    13,
    4,
    11,
    5
   ],
   "100": [
    111,
    13,
    5,
    11,
    6
   ],
   "101": [
    117,
    13,
    5,
    11,
    6
   ],
   "102": [
    123,
    13,
    4,
    11,
    5
   ],
   "103": [
    128,
    13,
    5,
    11,
    6
   ],
   "104": [
    134,
    13,
    5,
    11,
    6
   ],
   "105": [
    140,
    13,
    1,
    11,
    2
   ],
   "106": [
    142,
    13,
    3,
    11,
    4
   ],
   "107": [
    146,
    13,
    4,
    11,
    5
   ],
   "108": [
    151,
    13,
    2,
    11,
    3
   ],
   "109": [
    154,
    13,
    5,
    11,
    6
   ],
   "110": [
    160,
    13,
    5,
    11,
    6
   ],
   "111": [
    166,
    13,
    5,
    11,
    6
   ],
   "112": [
    172,
    13,
    5,
    11,
    6
   ],
   "113": [
    178,
    13,
    5,
    11,
    6
   ],
   "114": [
    184,
    13,
    4,
    11,
    5
   ],
   "115": [
    189,
    13,
    5,
    11,
    6
   ],
   "116": [
    195,
    13,
    4,
    11,
    5
   ],
   "117": [
    200,
    13,
    5,
    11,
    6
   ],
   "118": [
    206,
    13,
    5,
    11,
    6
   ],
   "119": [
    212,
    13,
    5,
    11,
    6
   ],
   "120": [
    218,
    13,
    5,
    11,
    6
   ],
   "121": [
    224,
    13,
    5,
    11,
    6
   ],
   "122": [
    230,
    13,
    5,
    11,
    6
   ],
   "123": [
    236,
    13,
    3,
    11,
    4
   ],
   "124": [
    240,
    13,
    1,
    11,
    2
   ],
   "125": [
    242,
    13,
    3,
    11,
    4
   ],
   "126": [
    246,
    13,
    5,
    11,
    6
   ],
   "161": [
    252,
    13,
    1,
    11,
    2
   ],
   "170": [
    1,
    25,
    3,
    11,
    4
   ],
   "171": [
    5,
    25,
    5,
    11,
    6
   ],
   "183": [
    11,
    25,
    1,
    11,
    2
   ],
   "186": [
    13,
    25,
    3,
    11,
    4
   ],
   "187": [
    17,
    25,
    5,
    11,
    6
   ],
   "191": [
    23,
    25,
    5,
    11,
    6
   ],
   "193": [
    29,
    25,
    5,
    11,
    6
   ],
   "201": [
    35,
    25,
    5,
    11,
    6
   ],
   "205": [
    41,
    25,
    3,
    11,
    4
   ],
   "209": [
    45,
    25,
    5,
    11,
    6
   ],
   "211": [
    51,
    25,
    5,
    11,
    6
   ],
   "218": [
    57,
    25,
    5,
    11,
    6
   ],
   "220": [
    63,
    25,
    5,
    11,
    6
   ],
   "225": [
    69,
    25,
    5,
    11,
    6
   ],
   "233": [
    75,
    25,
    5,
    11,
    6
   ],
   "237": [
    81,
    25,
    2,
    11,
    3
   ],
   "241": [
    84,
    25,
    5,
    11,
    6
   ],
   "243": [
    90,
    25,
    5,
    11,
    6
   ],
   "250": [
    96,
    25,
    5,
    11,
    6
   ],
   "252": [
    102,
    25,
    5,
    11,
    6
   ],
   "8212": [
    108,
    25,
    5,
    11,
    6
   ],
   "8230": [
    114,
    25,
    5,
    11,
    6
   ],
   "8364": [
    120,
    25,
    5,
    11,
    6
   ]
  }
 }
};
