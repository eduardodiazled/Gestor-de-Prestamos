import { NextResponse } from 'next/server'
import { supabase } from '@/lib/supabase/client'

export const dynamic = 'force-dynamic'

/**
 * Wakes the database so a free Supabase project does not pause.
 * Vercel Cron sends `Authorization: Bearer $CRON_SECRET` when that env var is set.
 * The route stays closed when the secret is missing or does not match.
 */
export async function GET(request: Request) {
    const secret = process.env.CRON_SECRET
    const header = request.headers.get('authorization')
    if (!secret || header !== `Bearer ${secret}`) {
        return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
    }

    try {
        const { error } = await supabase.from('profiles').select('id').limit(1)
        if (error) {
            return NextResponse.json({ success: false, error: error.message }, { status: 500 })
        }
        return NextResponse.json({
            success: true,
            timestamp: new Date().toISOString(),
            message: 'Database keep-alive succeeded',
        })
    } catch (error: unknown) {
        const message = error instanceof Error ? error.message : 'Unknown error'
        return NextResponse.json({ success: false, error: message }, { status: 500 })
    }
}
