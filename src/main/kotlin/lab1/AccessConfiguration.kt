package lab1

import lab1.infrastructure.jdbc.H2File
import lab1.infrastructure.jdbc.JdbcReadSession
import lab1.presentation.cli.HelpPrinter
import org.springframework.beans.factory.annotation.Value
import org.springframework.context.annotation.Bean
import org.springframework.context.annotation.Configuration

@Configuration(proxyBeanMethods = false)
class AccessConfiguration {
    @Bean
    fun h2File(@Value("\${lab.db.path}") path: String): H2File = H2File(path)

    // The CLI runner closes the session before returning an exit code.
    @Bean(destroyMethod = "")
    fun jdbcReadSession(database: H2File): JdbcReadSession = JdbcReadSession(database::connect)

    @Bean
    fun helpPrinter(): HelpPrinter = HelpPrinter(System.out)
}
