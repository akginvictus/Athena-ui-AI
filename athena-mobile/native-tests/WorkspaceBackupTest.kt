package com.akgadvisory.athena_mobile
import org.junit.Assert.*
import org.junit.Test
import java.io.File

class WorkspaceBackupTest {
    @Test fun encryptedRoundTripTamperWrongPassword() {
        val secret="local secret ORION-729"
        val password="a long test password"
        val bytes=WorkspaceBackup.encrypt(secret,password)
        assertFalse(String(bytes,Charsets.ISO_8859_1).contains(secret))
        val file=File.createTempFile("athena-test",".athena")
        try {
            file.writeBytes(bytes)
            assertEquals(secret,WorkspaceBackup.decrypt(file,password))
            try { WorkspaceBackup.decrypt(file,"different long password");fail("Wrong password accepted") } catch(_:javax.crypto.AEADBadTagException){}
            bytes[bytes.lastIndex]=(bytes.last().toInt() xor 1).toByte();file.writeBytes(bytes)
            try { WorkspaceBackup.decrypt(file,password);fail("Tampered data accepted") } catch(_:javax.crypto.AEADBadTagException){}
        } finally { file.delete() }
    }
}
