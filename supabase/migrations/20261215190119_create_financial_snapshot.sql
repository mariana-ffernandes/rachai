-- Cole em uma nova migration: create_financial_snapshot
CREATE OR REPLACE FUNCTION public.get_financial_snapshot(p_group_id UUID)
RETURNS JSONB
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = ''
AS $$
    SELECT jsonb_build_object(
        'trip', jsonb_build_object(
            'id', g.id,
            'name', g.name,
            'startDate', g.start_date,
            'endDate', g.end_date
        ),
        'members', COALESCE((
            SELECT jsonb_agg(jsonb_build_object(
                'id', m.id,
                'name', m.display_name
            ) ORDER BY m.id)
            FROM public.group_members m
            WHERE m.group_id = g.id
        ), '[]'::jsonb),
        'purchases', COALESCE((
            SELECT jsonb_agg(jsonb_build_object(
                'id', p.id,
                'description', p.description,
                'category', p.category,
                'estimatedAmount', p.estimated_amount,
                'createdAt', p.created_at,
                'participantIds', COALESCE((
                    SELECT jsonb_agg(pp.member_id ORDER BY pp.member_id)
                    FROM public.planned_purchase_participants pp
                    WHERE pp.group_id = g.id AND pp.purchase_id = p.id
                ), '[]'::jsonb)
            ) ORDER BY p.created_at DESC, p.id DESC)
            FROM public.planned_purchases p
            WHERE p.group_id = g.id
        ), '[]'::jsonb),
        'expenses', COALESCE((
            SELECT jsonb_agg(jsonb_build_object(
                'id', e.id,
                'description', e.description,
                'category', e.category,
                'amount', e.amount,
                'paidById', e.paid_by_id,
                'createdAt', e.created_at,
                'plannedPurchaseId', e.planned_purchase_id,
                'participantIds', COALESCE((
                    SELECT jsonb_agg(s.member_id ORDER BY s.member_id)
                    FROM public.expense_splits s
                    WHERE s.group_id = g.id AND s.expense_id = e.id
                ), '[]'::jsonb),
                'shares', COALESCE((
                    SELECT jsonb_object_agg(s.member_id::text, s.amount)
                    FROM public.expense_splits s
                    WHERE s.group_id = g.id AND s.expense_id = e.id
                ), '{}'::jsonb)
            ) ORDER BY e.created_at DESC, e.id DESC)
            FROM public.expenses e
            WHERE e.group_id = g.id
        ), '[]'::jsonb),
        'settlements', COALESCE((
            SELECT jsonb_agg(jsonb_build_object(
                'id', s.id,
                'fromMemberId', s.from_member_id,
                'toMemberId', s.to_member_id,
                'amount', s.amount,
                'createdAt', s.created_at
            ) ORDER BY s.created_at DESC, s.id DESC)
            FROM public.settlements s
            WHERE s.group_id = g.id
        ), '[]'::jsonb)
    )
    FROM public.groups g
    WHERE g.id = p_group_id;
$$;

REVOKE ALL ON FUNCTION public.get_financial_snapshot(UUID)
FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION public.get_financial_snapshot(UUID)
TO authenticated;
