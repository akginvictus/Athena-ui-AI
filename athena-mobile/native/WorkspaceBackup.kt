package com.akgadvisory.athena_mobile

import java.io.File
import java.security.SecureRandom
import javax.crypto.Cipher
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.PBEKeySpec
import javax.crypto.spec.SecretKeySpec

/** Versioned password-encrypted local backup. No device credentials or network. */
object WorkspaceBackup {
    private val MAGIC="ATHENA-BACKUP-1\n".toByteArray(Charsets.US_ASCII)
    private const val MAX=6*1024*1024
    private fun key(password:String,salt:ByteArray):SecretKeySpec {
        require(password.length in 12..256){"Use a password of 12–256 characters"}
        val spec=PBEKeySpec(password.toCharArray(),salt,600000,256)
        val raw=try{SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(spec).encoded}finally{spec.clearPassword()}
        return try{SecretKeySpec(raw,"AES")}finally{raw.fill(0)}
    }
    fun encrypt(text:String,password:String):ByteArray {
        val raw=text.toByteArray(Charsets.UTF_8);require(raw.size<=MAX){"Workspace exceeds backup limit"}
        val rng=SecureRandom();val salt=ByteArray(16).also(rng::nextBytes);val nonce=ByteArray(12).also(rng::nextBytes)
        val head=MAGIC+salt+nonce
        val cipher=Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE,key(password,salt),GCMParameterSpec(128,nonce));cipher.updateAAD(head)
        return try{head+cipher.doFinal(raw)}finally{raw.fill(0)}
    }
    fun decrypt(file:File,password:String):String {
        require(file.isFile&&file.length() in (MAGIC.size+44).toLong()..(MAX+MAGIC.size+44).toLong()){"Invalid backup size"}
        val all=file.readBytes()
        require(all.copyOfRange(0,MAGIC.size).contentEquals(MAGIC)){"Unsupported backup version"}
        val salt=all.copyOfRange(MAGIC.size,MAGIC.size+16)
        val nonce=all.copyOfRange(MAGIC.size+16,MAGIC.size+28)
        val head=all.copyOfRange(0,MAGIC.size+28)
        val cipher=Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE,key(password,salt),GCMParameterSpec(128,nonce));cipher.updateAAD(head)
        val raw=cipher.doFinal(all,MAGIC.size+28,all.size-MAGIC.size-28)
        return try{String(raw,Charsets.UTF_8)}finally{raw.fill(0)}
    }
}
