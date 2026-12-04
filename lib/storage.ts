import { supabase } from '@/lib/supabase/client'

/**
 * Stored document values are object paths inside the private `documents` bucket.
 * Older rows may contain a full storage URL; both forms are accepted.
 */
export function storageObjectPath(stored: string): string {
    const value = stored.trim()
    const markers = ['/object/public/documents/', '/object/sign/documents/', '/documents/']
    for (const marker of markers) {
        const index = value.indexOf(marker)
        if (index !== -1) {
            return decodeURIComponent(value.slice(index + marker.length).split('?')[0])
        }
    }
    return value.replace(/^\/+/, '')
}

export async function openStoredDocument(stored: string) {
    const path = storageObjectPath(stored)
    const { data, error } = await supabase.storage.from('documents').createSignedUrl(path, 60 * 10)
    if (error || !data?.signedUrl) {
        alert('No se pudo abrir el documento. Verifica que hayas iniciado sesión.')
        return
    }
    window.open(data.signedUrl, '_blank', 'noopener,noreferrer')
}
