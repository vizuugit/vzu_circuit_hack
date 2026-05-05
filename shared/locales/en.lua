Locales = Locales or {}

Locales['en'] = {
    -- ----------------------------------------------------------------
    -- Difficulty selection
    -- ----------------------------------------------------------------
    select_difficulty       = 'SELECT DIFFICULTY',
    difficulty_easy         = 'EASY',
    difficulty_medium       = 'MEDIUM',
    difficulty_hard         = 'HARD',
    difficulty_easy_desc    = '4x4 grid — 45s',
    difficulty_medium_desc  = '6x6 grid — 30s',
    difficulty_hard_desc    = '8x8 grid — 25s',

    -- ----------------------------------------------------------------
    -- Layout / panel headings
    -- ----------------------------------------------------------------
    rede_alvo               = 'TARGET NETWORK',
    objetivo                = 'OBJECTIVE',
    status                  = 'STATUS',
    tempo                   = 'TIME',
    conectividade           = 'CONNECTIVITY',
    nos_ativos              = 'ACTIVE NODES',
    pecas_disponiveis       = 'AVAILABLE PIECES',
    debrief                 = 'DEBRIEF',
    terminal_title          = 'TERMINAL',
    hackeando               = 'HACKING...',

    -- ----------------------------------------------------------------
    -- Gameplay
    -- ----------------------------------------------------------------
    conecte_objetivo        = 'Connect INPUT → OUTPUT by rotating the circuits.',
    instr_rotate            = 'ROTATE',
    instr_reverse           = 'REVERSE',
    instr_cancel            = 'CANCEL',
    esc_cancelar            = '[ESC] cancel',
    r_reiniciar             = '[R] restart',
    locking_in              = 'STABILIZING CONNECTION...',
    preparing_title         = 'INITIALIZING HACK',
    preparing_go            = 'GO',
    io_entrance             = 'INPUT',
    io_exit                 = 'OUTPUT',
    time_remaining          = 'TIME',
    connected_label         = 'CONNECTIVITY',

    -- ----------------------------------------------------------------
    -- Terminal log
    -- ----------------------------------------------------------------
    log_inicializando       = '> initializing hack...',
    log_conectando          = '> connecting to target',
    log_sinal               = '> signal detected',
    log_roteie              = '> route the circuit',
    log_completar           = '> to complete the hack',

    -- ----------------------------------------------------------------
    -- System log
    -- ----------------------------------------------------------------
    syslog_header           = '// target-system.log',
    syslog_01               = 'connecting...',
    syslog_02               = 'access: granted',
    syslog_03               = 'routing signal',
    syslog_04               = 'encryption: weak',
    syslog_05               = 'bypass: initiated',
    syslog_06               = 'find the path',
    syslog_07               = '...',
    syslog_08               = 'awaiting connection...',

    -- ----------------------------------------------------------------
    -- Debriefs
    -- ----------------------------------------------------------------
    debrief_easy            = 'Residential firewall, tier 1. Simple bypass, weak encryption.',
    debrief_medium          = 'Corporate network, tier 2. Multi-node routing, medium encryption.',
    debrief_hard            = 'Military-grade firewall, tier 3. Many nodes, high complexity. Proceed with care.',

    -- ----------------------------------------------------------------
    -- Result
    -- ----------------------------------------------------------------
    acesso_concedido        = 'ACCESS GRANTED',
    acesso_negado           = 'ACCESS DENIED',
    estabilizando           = 'STABILIZING CONNECTION...',
    success_title           = 'ACCESS GRANTED',
    success_subtitle        = 'connection established',
    fail_title              = 'ACCESS DENIED',
    fail_timeout            = 'time expired',
    fail_escape             = 'cancelled',
    fail_unknown            = 'validation failed',
    time_label              = 'TIME',

    -- ----------------------------------------------------------------
    -- Branding / errors
    -- ----------------------------------------------------------------
    powered_by              = 'POWERED BY VZU',
    err_disabled            = 'Circuit Hack is disabled.',
    err_invalid_diff        = 'Invalid difficulty.',
    err_already_active      = 'You are already in a hack.',
    err_anticheat           = 'Submission rejected by anti-cheat.',
    err_rate_limited        = 'Too many attempts. Wait a moment.',

    -- ----------------------------------------------------------------
    -- Notifications
    -- %d is replaced with seconds remaining.
    -- ----------------------------------------------------------------
    cooldown_wait           = 'Wait %ds before trying again',
    cooldown_title          = 'Circuit Hack',
    cooldown_help           = 'CIRCUIT HACK ~r~Wait %ds',
}
