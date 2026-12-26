package lab1

import lab1.infrastructure.jdbc.DatabaseFailure
import lab1.infrastructure.jdbc.JdbcReadSession
import lab1.presentation.cli.CliApplication
import lab1.presentation.cli.ExitCodeMapper
import org.slf4j.LoggerFactory
import org.springframework.boot.CommandLineRunner
import org.springframework.boot.ExitCodeGenerator
import org.springframework.stereotype.Component

@Component
internal class AccessCommandLineRunner(
    private val cli: CliApplication,
    private val session: JdbcReadSession,
    private val invocation: CliInvocation
) : CommandLineRunner, ExitCodeGenerator {
    private val logger = LoggerFactory.getLogger(AccessCommandLineRunner::class.java)
    private var resultCode = ExitCodeMapper.APPLICATION_ERROR

    override fun run(vararg args: String) {
        resultCode = try {
            session.use { cli.execute(invocation.arguments) }
        } catch (_: DatabaseFailure.Connection) {
            logger.warn("Could not connect to the H2 database")
            ExitCodeMapper.DATABASE_CONNECTION_ERROR
        } catch (_: DatabaseFailure.Query) {
            logger.warn("H2 query or transaction failed")
            ExitCodeMapper.DATABASE_QUERY_ERROR
        }

        logger.info("CLI completed with exit code {}", resultCode)
    }

    override fun getExitCode(): Int = resultCode
}
