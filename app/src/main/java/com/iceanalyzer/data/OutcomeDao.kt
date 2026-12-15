package com.iceanalyzer.data
import androidx.room.Dao
import androidx.room.Insert
import androidx.room.Query
import kotlinx.coroutines.flow.Flow

@Dao
interface OutcomeDao {
    @Insert suspend fun insert(o: OutcomeEntity)
    @Query("SELECT * FROM outcomes ORDER BY id ASC") fun all(): Flow<List<OutcomeEntity>>
    @Query("DELETE FROM outcomes") suspend fun clear()
    @Query("DELETE FROM outcomes WHERE id = (SELECT id FROM outcomes ORDER BY id DESC LIMIT 1)")
    suspend fun deleteLast()
}