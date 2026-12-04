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
    // Open during the click, before the signed-URL request, so the browser
    // still treats this as a user gesture.
    const popup = window.open('about:blank', '_blank')
    try {
        const path = storageObjectPath(stored)
        const { data, error } = await supabase.storage.from('documents').createSignedUrl(path, 60 * 10)
        if (error || !data?.signedUrl) {
            popup?.close()
            alert('No se pudo abrir el documento. Verifica que hayas iniciado sesión.')
            return
        }
        if (popup) {
            popup.opener = null
            popup.location.href = data.signedUrl
        } else {
            window.location.assign(data.signedUrl)
        }
    } catch {
        popup?.close()
        alert('No se pudo abrir el documento. Verifica que hayas iniciado sesión.')
    }
}
