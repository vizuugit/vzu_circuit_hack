Locales = Locales or {}

Locales['pt-BR'] = {
    -- ----------------------------------------------------------------
    -- Difficulty selection
    -- ----------------------------------------------------------------
    select_difficulty       = 'SELECIONE A DIFICULDADE',
    difficulty_easy         = 'FÁCIL',
    difficulty_medium       = 'MÉDIO',
    difficulty_hard         = 'DIFÍCIL',
    difficulty_easy_desc    = 'Grid 4x4 — 45s',
    difficulty_medium_desc  = 'Grid 6x6 — 30s',
    difficulty_hard_desc    = 'Grid 8x8 — 25s',

    -- ----------------------------------------------------------------
    -- Layout / panel headings
    -- ----------------------------------------------------------------
    rede_alvo               = 'REDE ALVO',
    objetivo                = 'OBJETIVO',
    status                  = 'STATUS',
    tempo                   = 'TEMPO',
    conectividade           = 'CONECTIVIDADE',
    nos_ativos              = 'NÓS ATIVOS',
    pecas_disponiveis       = 'PEÇAS DISPONÍVEIS',
    debrief                 = 'DEBRIEF',
    terminal_title          = 'TERMINAL',
    hackeando               = 'HACKEANDO...',

    -- ----------------------------------------------------------------
    -- Gameplay strings
    -- ----------------------------------------------------------------
    conecte_objetivo        = 'Conecte ENTRADA → SAÍDA rotacionando os circuitos.',
    instr_rotate            = 'ROTACIONAR',
    instr_reverse           = 'REVERTER',
    instr_cancel            = 'CANCELAR',
    esc_cancelar            = '[ESC] cancelar',
    r_reiniciar             = '[R] reiniciar',
    locking_in              = 'ESTABILIZANDO CONEXÃO...',
    preparing_title         = 'INICIANDO HACK',
    preparing_go            = 'GO',

    -- (legacy / used by some screens)
    io_entrance             = 'ENTRADA',
    io_exit                 = 'SAÍDA',
    time_remaining          = 'TEMPO',
    connected_label         = 'CONECTIVIDADE',

    -- ----------------------------------------------------------------
    -- Terminal log (right panel, top)
    -- ----------------------------------------------------------------
    log_inicializando       = '> inicializando hack...',
    log_conectando          = '> conectando ao alvo',
    log_sinal               = '> sinal detectado',
    log_roteie              = '> roteie o circuito',
    log_completar           = '> para completar o hack',

    -- ----------------------------------------------------------------
    -- System log (left panel, middle)
    -- ----------------------------------------------------------------
    syslog_header           = '// sistema-alvo.log',
    syslog_01               = 'conectando...',
    syslog_02               = 'acesso: permitido',
    syslog_03               = 'roteando sinal',
    syslog_04               = 'criptografia: fraca',
    syslog_05               = 'bypass: iniciado',
    syslog_06               = 'encontre o caminho',
    syslog_07               = '...',
    syslog_08               = 'aguardando conexão...',

    -- ----------------------------------------------------------------
    -- Debriefs (right panel, bottom)
    -- ----------------------------------------------------------------
    debrief_easy            = 'Sistema firewall residencial nível 1. Bypass simples, baixa criptografia.',
    debrief_medium          = 'Sistema corporativo nível 2. Routing multi-nó, criptografia média.',
    debrief_hard            = 'Sistema firewall militar nível 3. Múltiplos nós, alta complexidade. Procede com cautela.',

    -- ----------------------------------------------------------------
    -- Result
    -- ----------------------------------------------------------------
    acesso_concedido        = 'ACESSO CONCEDIDO',
    acesso_negado           = 'ACESSO NEGADO',
    estabilizando           = 'ESTABILIZANDO CONEXÃO...',
    success_title           = 'ACESSO CONCEDIDO',
    success_subtitle        = 'conexão estabelecida',
    fail_title              = 'ACESSO NEGADO',
    fail_timeout            = 'tempo esgotado',
    fail_escape             = 'cancelado pelo usuário',
    fail_unknown            = 'falha de validação',
    time_label              = 'TEMPO',

    -- ----------------------------------------------------------------
    -- Branding / errors
    -- ----------------------------------------------------------------
    powered_by              = 'POWERED BY VZU',
    err_disabled            = 'Circuit Hack está desativado.',
    err_invalid_diff        = 'Dificuldade inválida.',
    err_already_active      = 'Você já está em um hack.',
    err_anticheat           = 'Submit rejeitado por anti-cheat.',
    err_rate_limited        = 'Muitas tentativas. Aguarde.',

    -- ----------------------------------------------------------------
    -- Notifications
    -- %d é substituído pelos segundos restantes.
    -- ----------------------------------------------------------------
    cooldown_wait           = 'Aguarde %ds antes de tentar novamente',
    cooldown_title          = 'Circuit Hack',
    cooldown_help           = 'CIRCUIT HACK ~r~Aguarde %ds',
}
