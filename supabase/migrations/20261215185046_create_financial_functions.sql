
-- =====================================================
-- RACHAÍ - Funções auxiliares
-- =====================================================

CREATE OR REPLACE FUNCTION private.lock_financial_group(
    p_group_id UUID
)
RETURNS VOID
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
    IF auth.uid() IS NULL
       OR NOT private.is_group_member(p_group_id)
    THEN
        RAISE EXCEPTION 'Acesso ao grupo não autorizado.';
    END IF;

    -- Serializa operações financeiras do mesmo grupo
    PERFORM 1
    FROM public.groups
    WHERE id = p_group_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Grupo não encontrado.';
    END IF;
END;
$$;


CREATE OR REPLACE FUNCTION private.validate_participants(
    p_group_id UUID,
    p_participant_ids INTEGER[]
)
RETURNS INTEGER[]
LANGUAGE plpgsql
SET search_path = ''
AS $$
DECLARE
    v_ids INTEGER[];
BEGIN
    IF p_participant_ids IS NULL
       OR cardinality(p_participant_ids) = 0
       OR array_position(p_participant_ids, NULL) IS NOT NULL
    THEN
        RAISE EXCEPTION
            'Selecione participantes válidos.';
    END IF;

    SELECT array_agg(DISTINCT u.id ORDER BY u.id)
    INTO v_ids
    FROM unnest(p_participant_ids) AS u(id);

    IF EXISTS (
        SELECT 1
        FROM unnest(v_ids) AS u(id)
        WHERE NOT EXISTS (
            SELECT 1
            FROM public.group_members gm
            WHERE gm.group_id = p_group_id
              AND gm.id = u.id
        )
    ) THEN
        RAISE EXCEPTION
            'Existe um participante inválido.';
    END IF;

    RETURN v_ids;
END;
$$;


REVOKE ALL ON FUNCTION
    private.lock_financial_group(UUID)
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION
    private.validate_participants(UUID, INTEGER[])
FROM PUBLIC, anon, authenticated;


-- =====================================================
-- Compras planejadas
-- =====================================================

CREATE OR REPLACE FUNCTION public.create_planned_purchase(
    p_group_id UUID,
    p_description TEXT,
    p_category TEXT,
    p_estimated_amount BIGINT,
    p_participant_ids INTEGER[]
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_purchase_id UUID;
    v_ids INTEGER[];
BEGIN
    PERFORM private.lock_financial_group(p_group_id);

    v_ids := private.validate_participants(
        p_group_id,
        p_participant_ids
    );

    INSERT INTO public.planned_purchases (
        group_id,
        description,
        category,
        estimated_amount
    )
    VALUES (
        p_group_id,
        trim(p_description),
        p_category,
        p_estimated_amount
    )
    RETURNING id INTO v_purchase_id;

    INSERT INTO public.planned_purchase_participants (
        purchase_id,
        group_id,
        member_id
    )
    SELECT
        v_purchase_id,
        p_group_id,
        u.id
    FROM unnest(v_ids) AS u(id);

    RETURN v_purchase_id;
END;
$$;


-- =====================================================
-- Despesas realizadas
-- =====================================================

CREATE OR REPLACE FUNCTION public.create_expense(
    p_group_id UUID,
    p_description TEXT,
    p_category TEXT,
    p_amount BIGINT,
    p_paid_by_id INTEGER,
    p_participant_ids INTEGER[],
    p_planned_purchase_id UUID DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_expense_id UUID;
    v_ids INTEGER[];
    v_count INTEGER;
    v_base_amount BIGINT;
    v_remainder BIGINT;
BEGIN
    PERFORM private.lock_financial_group(p_group_id);

    v_ids := private.validate_participants(
        p_group_id,
        p_participant_ids
    );

    IF p_amount IS NULL OR p_amount <= 0 THEN
        RAISE EXCEPTION 'Valor da despesa inválido.';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM public.group_members
        WHERE group_id = p_group_id
          AND id = p_paid_by_id
    ) THEN
        RAISE EXCEPTION 'Pagador inválido.';
    END IF;

    -- Validação da compra vinculada
    IF p_planned_purchase_id IS NOT NULL THEN

        IF NOT EXISTS (
            SELECT 1
            FROM public.planned_purchases
            WHERE id = p_planned_purchase_id
              AND group_id = p_group_id
        ) THEN
            RAISE EXCEPTION
                'Compra planejada não encontrada.';
        END IF;

        IF EXISTS (
            SELECT 1
            FROM public.expenses
            WHERE planned_purchase_id = p_planned_purchase_id
        ) THEN
            RAISE EXCEPTION
                'Esta compra já possui uma despesa registrada.';
        END IF;

    END IF;

    -- Cadastro da despesa
    INSERT INTO public.expenses (
        group_id,
        description,
        category,
        amount,
        paid_by_id,
        planned_purchase_id
    )
    VALUES (
        p_group_id,
        trim(p_description),
        p_category,
        p_amount,
        p_paid_by_id,
        p_planned_purchase_id
    )
    RETURNING id INTO v_expense_id;

    -- Cálculo do rateio em centavos
    v_count := cardinality(v_ids);
    v_base_amount := p_amount / v_count;
    v_remainder := p_amount % v_count;

    INSERT INTO public.expense_splits (
        expense_id,
        group_id,
        member_id,
        amount
    )
    SELECT
        v_expense_id,
        p_group_id,
        u.id,
        v_base_amount +
            CASE
                WHEN u.position <= v_remainder THEN 1
                ELSE 0
            END
    FROM unnest(v_ids)
        WITH ORDINALITY AS u(id, position);

    RETURN v_expense_id;
END;
$$;


-- =====================================================
-- Exclusão de compras
-- =====================================================

CREATE OR REPLACE FUNCTION public.delete_planned_purchase(
    p_group_id UUID,
    p_purchase_id UUID
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    PERFORM private.lock_financial_group(p_group_id);

    IF EXISTS (
        SELECT 1
        FROM public.expenses
        WHERE planned_purchase_id = p_purchase_id
          AND group_id = p_group_id
    ) THEN
        RAISE EXCEPTION
            'Não é possível excluir uma compra realizada.';
    END IF;

    DELETE FROM public.planned_purchases
    WHERE id = p_purchase_id
      AND group_id = p_group_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Compra não encontrada.';
    END IF;
END;
$$;


-- =====================================================
-- Exclusão de despesas
-- =====================================================

CREATE OR REPLACE FUNCTION public.delete_expense(
    p_group_id UUID,
    p_expense_id UUID
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    PERFORM private.lock_financial_group(p_group_id);

    DELETE FROM public.expenses
    WHERE id = p_expense_id
      AND group_id = p_group_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Despesa não encontrada.';
    END IF;
END;
$$;


-- =====================================================
-- Saldo individual
-- =====================================================

CREATE OR REPLACE FUNCTION private.get_member_balance(
    p_group_id UUID,
    p_member_id INTEGER
)
RETURNS NUMERIC
LANGUAGE sql
STABLE
SET search_path = ''
AS $$
    SELECT

        -- Despesas pagas
        COALESCE((
            SELECT SUM(amount)
            FROM public.expenses
            WHERE group_id = p_group_id
              AND paid_by_id = p_member_id
        ), 0)

        -- Responsabilidade financeira
        - COALESCE((
            SELECT SUM(amount)
            FROM public.expense_splits
            WHERE group_id = p_group_id
              AND member_id = p_member_id
        ), 0)

        -- Acertos enviados
        + COALESCE((
            SELECT SUM(amount)
            FROM public.settlements
            WHERE group_id = p_group_id
              AND from_member_id = p_member_id
        ), 0)

        -- Acertos recebidos
        - COALESCE((
            SELECT SUM(amount)
            FROM public.settlements
            WHERE group_id = p_group_id
              AND to_member_id = p_member_id
        ), 0);
$$;

REVOKE ALL ON FUNCTION
    private.get_member_balance(UUID, INTEGER)
FROM PUBLIC, anon, authenticated;


-- =====================================================
-- Registro de pagamentos
-- =====================================================

CREATE OR REPLACE FUNCTION public.register_settlement(
    p_group_id UUID,
    p_from_member_id INTEGER,
    p_to_member_id INTEGER,
    p_amount BIGINT
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_settlement_id UUID;
    v_from_balance NUMERIC;
    v_to_balance NUMERIC;
BEGIN
    PERFORM private.lock_financial_group(p_group_id);

    IF p_amount IS NULL OR p_amount <= 0 THEN
        RAISE EXCEPTION 'Valor inválido.';
    END IF;

    IF p_from_member_id IS NULL
       OR p_to_member_id IS NULL
       OR p_from_member_id = p_to_member_id
    THEN
        RAISE EXCEPTION 'Transferência inválida.';
    END IF;

    PERFORM private.validate_participants(
        p_group_id,
        ARRAY[p_from_member_id, p_to_member_id]
    );

    v_from_balance := private.get_member_balance(
        p_group_id,
        p_from_member_id
    );

    v_to_balance := private.get_member_balance(
        p_group_id,
        p_to_member_id
    );

    IF v_from_balance >= 0 THEN
        RAISE EXCEPTION
            'O pagador não possui saldo devedor.';
    END IF;

    IF v_to_balance <= 0 THEN
        RAISE EXCEPTION
            'O destinatário não possui saldo a receber.';
    END IF;

    IF p_amount > LEAST(
        ABS(v_from_balance),
        v_to_balance
    ) THEN
        RAISE EXCEPTION
            'O pagamento excede o saldo pendente.';
    END IF;

    INSERT INTO public.settlements (
        group_id,
        from_member_id,
        to_member_id,
        amount
    )
    VALUES (
        p_group_id,
        p_from_member_id,
        p_to_member_id,
        p_amount
    )
    RETURNING id INTO v_settlement_id;

    RETURN v_settlement_id;
END;
$$;


-- =====================================================
-- Permissões das funções RPC
-- =====================================================

REVOKE ALL ON FUNCTION
    public.create_planned_purchase(
        UUID, TEXT, TEXT, BIGINT, INTEGER[]
    ),
    public.create_expense(
        UUID, TEXT, TEXT, BIGINT, INTEGER, INTEGER[], UUID
    ),
    public.delete_planned_purchase(UUID, UUID),
    public.delete_expense(UUID, UUID),
    public.register_settlement(
        UUID, INTEGER, INTEGER, BIGINT
    )
FROM PUBLIC, anon, authenticated;


GRANT EXECUTE ON FUNCTION
    public.create_planned_purchase(
        UUID, TEXT, TEXT, BIGINT, INTEGER[]
    ),
    public.create_expense(
        UUID, TEXT, TEXT, BIGINT, INTEGER, INTEGER[], UUID
    ),
    public.delete_planned_purchase(UUID, UUID),
    public.delete_expense(UUID, UUID),
    public.register_settlement(
        UUID, INTEGER, INTEGER, BIGINT
    )
TO authenticated;
